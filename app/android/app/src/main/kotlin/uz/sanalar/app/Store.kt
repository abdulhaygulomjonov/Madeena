package uz.sanalar.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.UserManager
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

object Store {
    const val NXT = "alarm_next"
    const val MISS_MS = 20 * 60 * 1000L
    const val AL = "alarms"
    const val NEED = "need"
    const val LVL = "lvl"
    const val MODE = "mode"
    const val QS = "qs"
    const val FIRED = "fired"
    const val ACODES = "alarm_codes"
    const val NOT = "notifs"
    const val NCODES = "notif_codes"
    const val WID = "widget"

    const val SHOWN = "notif_shown"
    const val WINDOW = 450
    const val CATCHUP_MS = 45 * 60 * 1000L
    const val FRESH_MS = 5 * 60 * 1000L
    const val MAX_FRESH = 5
    const val HB_MS = 20 * 60 * 1000L
    const val HB_CODE = 7771

    const val SND = "snd_cfg"
    const val SNDN = "snd_name"

    @Volatile
    private var moved = false

    @JvmStatic
    fun dctx(c: Context): Context {
        val a = c.applicationContext ?: c
        if (Build.VERSION.SDK_INT >= 24) {
            try {
                val d = a.createDeviceProtectedStorageContext()
                if (!moved) {
                    var unlocked = true
                    try {
                        unlocked = (a.getSystemService(Context.USER_SERVICE) as UserManager).isUserUnlocked
                    } catch (_: Exception) {
                    }
                    if (unlocked) {
                        try {
                            d.moveSharedPreferencesFrom(a, "tracker_native")
                        } catch (_: Exception) {
                        }
                        moved = true
                    }
                }
                return d
            } catch (_: Exception) {
            }
        }
        return a
    }

    @JvmStatic
    fun p(c: Context): SharedPreferences = dctx(c).getSharedPreferences("tracker_native", Context.MODE_PRIVATE)

    /** Eski versiyalardan qolgan sozlamalarni bir marta o'chiradi. */
    @JvmStatic
    fun cleanLegacy(c: Context) {
        val sp = p(c)
        if (sp.getBoolean("legacy_clean_1", false)) return
        val e = sp.edit()
        for (k in sp.all.keys) {
            if (k.startsWith("blk_") || k.startsWith("al_") || k.startsWith("sx_") ||
                k.startsWith("sb_") || k.startsWith("rel_") || k.startsWith("pg_") ||
                k.startsWith("nf_") || k == "nf" || k == "nfAllow"
            ) e.remove(k)
        }
        e.putBoolean("legacy_clean_1", true).apply()
    }

    @JvmStatic
    fun flags(): Int {
        var f = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= 23) f = f or PendingIntent.FLAG_IMMUTABLE
        return f
    }

    @JvmStatic
    fun am(c: Context): AlarmManager = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    @JvmStatic
    fun canExact(am: AlarmManager): Boolean {
        return if (Build.VERSION.SDK_INT >= 31) {
            try {
                am.canScheduleExactAlarms()
            } catch (_: Exception) {
                false
            }
        } else true
    }

    @JvmStatic
    fun setExact(am: AlarmManager, ts: Long, pi: PendingIntent, exact: Boolean): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= 23) {
                if (exact) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, ts, pi)
                else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, ts, pi)
            } else {
                am.setExact(AlarmManager.RTC_WAKEUP, ts, pi)
            }
            true
        } catch (_: SecurityException) {
            try {
                if (Build.VERSION.SDK_INT >= 23) am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, ts, pi)
                else am.set(AlarmManager.RTC_WAKEUP, ts, pi)
                true
            } catch (_: Exception) {
                false
            }
        } catch (_: Exception) {
            false
        }
    }

    @JvmStatic
    fun saveNotifs(c: Context, json: String) {
        fireDue(c)
        p(c).edit().putString(NOT, json).apply()
        scheduleNotifs(c)
    }

    @JvmStatic
    fun scheduleNotifs(c: Context) {
        scheduleNotifs(c, true, false)
    }

    @Synchronized
    @JvmStatic
    fun scheduleNotifs(c: Context, full: Boolean, catchUp: Boolean) {
        fireDue(c, catchUp)
        val now = HashSet<String>()
        try {
            val am = am(c)
            val sp = p(c)
            val cur = System.currentTimeMillis()
            val old = sp.getStringSet(NCODES, emptySet()) ?: emptySet()
            if (full) {
                for (s in old) {
                    try {
                        val code = s.split("|")[0].toInt()
                        am.cancel(PendingIntent.getBroadcast(c, code, Intent(c, NotifReceiver::class.java), flags()))
                    } catch (_: Exception) {
                    }
                }
            } else {
                for (s in old) {
                    try {
                        if (s.split("|")[1].toLong() > cur) now.add(s)
                    } catch (_: Exception) {
                    }
                }
            }
            val arr = JSONArray(sp.getString(NOT, "[]") ?: "[]")
            val exact = canExact(am)
            val used = HashSet<Int>()
            var n = 0
            for (i in 0 until arr.length()) {
                if (n >= WINDOW) break
                try {
                    val o = arr.getJSONObject(i)
                    val ts = o.optLong("ts", 0)
                    if (ts <= cur) continue
                    val id = o.optString("id")
                    var code = ("n$id").hashCode()
                    while (!used.add(code)) code++
                    val `in` = Intent(c, NotifReceiver::class.java).apply {
                        putExtra("id", code)
                        putExtra("sid", id)
                        putExtra("ts", ts)
                        putExtra("ch", o.optString("ch", "dates"))
                        putExtra("title", o.optString("title", ""))
                        putExtra("body", o.optString("body", ""))
                    }
                    val pi = PendingIntent.getBroadcast(c, code, `in`, flags())
                    if (!setExact(am, ts, pi, exact)) break
                    now.add("$code|$ts")
                    n++
                } catch (_: Exception) {
                }
            }
            val h = Intent(c, NotifReceiver::class.java).apply { putExtra("hb", true) }
            val hp = PendingIntent.getBroadcast(c, HB_CODE, h, flags())
            if (n > 0 || Live.on(c)) setExact(am, cur + HB_MS, hp, false)
            else am.cancel(hp)
        } catch (_: Exception) {
        }
        try {
            p(c).edit().putStringSet(NCODES, now).apply()
        } catch (_: Exception) {
        }
        try {
            Live.refresh(c)
        } catch (_: Throwable) {
        }
        KeepService.ensure(c)
        LockService.ensure(c)
    }

    @JvmStatic
    @JvmOverloads
    @Synchronized
    fun fireDue(c: Context, allowStale: Boolean = false) {
        try {
            val sp = p(c)
            val arr = JSONArray(sp.getString(NOT, "[]") ?: "[]")
            val cur = System.currentTimeMillis()
            val fresh = ArrayList<JSONObject>()
            val stale = ArrayList<JSONObject>()
            for (i in 0 until arr.length()) {
                try {
                    val o = arr.getJSONObject(i)
                    val ts = o.optLong("ts", 0)
                    if (ts <= 0 || ts > cur || cur - ts > CATCHUP_MS) continue
                    if (o.optString("id").isEmpty()) continue
                    if (!Notif.canShow(c, o.optString("ch", "dates"))) continue
                    if (cur - ts <= FRESH_MS) fresh.add(o) else stale.add(o)
                } catch (_: Exception) {
                }
            }
            val byTs = Comparator<JSONObject> { x, y ->
                x.optLong("ts", 0).compareTo(y.optLong("ts", 0))
            }
            stale.sortWith(byTs)
            fresh.sortWith(byTs)
            for (i in stale.indices) {
                val o = stale[i]
                val showIt = allowStale && i == stale.size - 1
                if (showIt) showDue(c, o)
                else claim(c, o.optString("id"), o.optLong("ts"))
            }
            val skip = maxOf(0, fresh.size - MAX_FRESH)
            for (i in fresh.indices) {
                val o = fresh[i]
                if (i < skip) claim(c, o.optString("id"), o.optLong("ts"))
                else showDue(c, o)
            }
        } catch (_: Throwable) {
        }
    }

    private fun showDue(c: Context, o: JSONObject) {
        try {
            val id = o.optString("id")
            val ts = o.optLong("ts", 0)
            val ch = o.optString("ch", "dates")
            if (!claim(c, id, ts)) return
            Notif.show(c, ("n$id").hashCode(), ch, o.optString("title", ""), o.optString("body", ""), ts)
        } catch (_: Throwable) {
        }
    }

    @Synchronized
    @JvmStatic
    fun claim(c: Context, id: String?, ts: Long): Boolean {
        try {
            if (id.isNullOrEmpty()) return true
            val key = "$id|$ts"
            val sp = p(c)
            val a = JSONArray(sp.getString(SHOWN, "[]") ?: "[]")
            val lim = System.currentTimeMillis() - 7L * 24 * 3600 * 1000
            val keep = ArrayList<String>()
            for (i in 0 until a.length()) {
                val s = a.getString(i)
                if (s == key) return false
                val k = s.lastIndexOf('|')
                val t = try {
                    if (k >= 0) s.substring(k + 1).toLong() else 0L
                } catch (_: Exception) {
                    0L
                }
                if (t > 0 && t < lim) continue
                keep.add(s)
            }
            keep.add(key)
            val b = JSONArray()
            for (i in maxOf(0, keep.size - 1500) until keep.size) b.put(keep[i])
            sp.edit().putString(SHOWN, b.toString()).apply()
        } catch (_: Exception) {
        }
        return true
    }

    @JvmStatic
    fun saveWidget(c: Context, json: String) {
        p(c).edit().putString(WID, json).apply()
        TrackerWidget.updateAll(c)
    }

    @JvmStatic
    fun saveSnd(c: Context, json: String?) {
        p(c).edit().putString(SND, json ?: "{}").apply()
    }

    @JvmStatic
    fun sndInt(c: Context, k: String, d: Int): Int {
        return try {
            JSONObject(p(c).getString(SND, "{}") ?: "{}").optInt(k, d)
        } catch (_: Exception) {
            d
        }
    }

    @JvmStatic
    fun sndFile(c: Context): File = File(c.filesDir, "alarm_sound")

    @JvmStatic
    @Throws(Exception::class)
    fun setSource(c: Context, mp: MediaPlayer) {
        val f = sndFile(c)
        if (f.exists() && f.length() > 0) {
            try {
                mp.setDataSource(f.absolutePath)
                return
            } catch (_: Exception) {
                mp.reset()
            }
        }
        var u = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
        if (u == null) u = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
        mp.setDataSource(c, u)
    }

    @JvmStatic
    fun alarmAttrs(): AudioAttributes {
        return AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
    }

    @JvmStatic
    fun gain(v: Float): Float = Math.pow(v.coerceIn(0f, 1f).toDouble(), 1.5).toFloat()
}
