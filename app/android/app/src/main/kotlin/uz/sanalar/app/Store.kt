package uz.sanalar.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.os.UserManager
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject

object Store {
    const val NOT = "notifs"
    const val NCODES = "notif_codes"
    const val SNOOZE = "notif_snoozed"
    const val WID = "widget"

    const val SHOWN = "notif_shown"
    const val WINDOW = 450
    const val CATCHUP_MS = 45 * 60 * 1000L
    const val FRESH_MS = 5 * 60 * 1000L
    const val MAX_FRESH = 5
    const val HB_MS = 20 * 60 * 1000L
    const val HB_CODE = 7771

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
                    } catch (_e: Exception) { Store.log(_e) }
                    if (unlocked) {
                        try {
                            d.moveSharedPreferencesFrom(a, "tracker_native")
                        } catch (_e: Exception) { Store.log(_e) }
                        moved = true
                    }
                }
                return d
            } catch (_e: Exception) { Store.log(_e) }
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
            if (Rules.isLegacyKey(k)) e.remove(k)
        }
        e.putBoolean("legacy_clean_1", true).apply()
    }

    /**
     * Ilova birinchi marta o'rnatilganda: qulflash ekrani vidjeti O'CHIQ, yordamchi tugma YONIQ.
     * Yangilanayotgan (eski) foydalanuvchilarning sozlamalariga tegmaydi.
     */
    @JvmStatic
    fun firstRun(c: Context) {
        try {
            val sp = p(c)
            if (sp.getBoolean("defaults_v1", false)) return
            val e = sp.edit()
            if (sp.all.isEmpty()) e.putBoolean("lockscr", false).putBoolean("ast_on", true)
            e.putBoolean("defaults_v1", true).apply()
        } catch (_e: Throwable) { Store.log(_e) }
    }

    @JvmStatic
    fun flags(): Int {
        var f = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= 23) f = f or PendingIntent.FLAG_IMMUTABLE
        return f
    }

    @JvmStatic
    fun am(c: Context): AlarmManager = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    /** Xatoni jim yutmasdan logcat'ga yozadi (release'da ham ko'rinadi: Log.w). */
    @JvmStatic
    fun log(t: Throwable) {
        try {
            Log.w("Madeena", t.toString(), t)
        } catch (_: Throwable) {
            // logning o'zi xato bersa, boshqa ilojimiz yo'q: rekursiyaga yo'l qo'ymaymiz
        }
    }

    /** Aniq signal ruxsati berilganmi (Android 12+ da foydalanuvchi o'chirib qo'yishi mumkin). */
    @JvmStatic
    fun canExact(am: AlarmManager): Boolean {
        return try {
            Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms()
        } catch (t: Throwable) {
            log(t)
            false
        }
    }

    /**
     * Rejalashtirilgan vaqtda (Doze paytida ham) ishga tushadigan signal.
     * Ruxsat bo'lsa aniq (namoz va eslatmalar kechikmaydi), bo'lmasa oddiy signalga qaytadi.
     */
    @JvmStatic
    fun setAt(am: AlarmManager, ts: Long, pi: PendingIntent): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= 23) {
                if (canExact(am)) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, ts, pi)
                else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, ts, pi)
            } else {
                am.set(AlarmManager.RTC_WAKEUP, ts, pi)
            }
            true
        } catch (t: Exception) {
            // SecurityException (ruxsat olib qo'yilgan) bo'lsa ham eslatma yo'qolmasin
            log(t)
            try {
                am.set(AlarmManager.RTC_WAKEUP, ts, pi)
                true
            } catch (t2: Exception) {
                log(t2)
                false
            }
        }
    }

    @JvmStatic
    fun saveNotifs(c: Context, json: String): Boolean {
        JSONArray(json) // buzilgan ro'yxat eskisini bosib yubormasin
        fireDue(c)
        val saved = p(c).edit().putString(NOT, json).commit()
        return scheduleNotifs(c) && saved
    }

    /** "10 daqiqadan keyin": alohida saqlanadi, ro'yxat yangilansa ham, reboot'dan keyin ham qoladi. */
    @Synchronized
    @JvmStatic
    fun addSnooze(c: Context, o: JSONObject) {
        val old = JSONArray(p(c).getString(SNOOZE, "[]") ?: "[]")
        val lim = System.currentTimeMillis() - CATCHUP_MS
        val next = JSONArray()
        for (i in 0 until old.length()) {
            val x = old.getJSONObject(i)
            if (x.optLong("ts", 0) >= lim) next.put(x)
        }
        next.put(o)
        p(c).edit().putString(SNOOZE, next.toString()).commit()
    }

    /** Kechiktirilganlar birinchi (WINDOW chegarasiga tushib qolmasin), keyin asosiy ro'yxat. */
    private fun pending(sp: SharedPreferences): JSONArray {
        val out = JSONArray()
        for (key in arrayOf(SNOOZE, NOT)) {
            try {
                val a = JSONArray(sp.getString(key, "[]") ?: "[]")
                for (i in 0 until a.length()) out.put(a.get(i))
            } catch (_e: Exception) { log(_e) }
        }
        return out
    }

    @JvmStatic
    fun scheduleNotifs(c: Context): Boolean = scheduleNotifs(c, true, false)

    @Synchronized
    @JvmStatic
    fun scheduleNotifs(c: Context, full: Boolean, catchUp: Boolean): Boolean {
        var ok = true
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
                    } catch (_e: Exception) { Store.log(_e) }
                }
            } else {
                for (s in old) {
                    try {
                        if (s.split("|")[1].toLong() > cur) now.add(s)
                    } catch (_e: Exception) { Store.log(_e) }
                }
            }
            val arr = pending(sp)
            val used = HashSet<Int>()
            var n = 0
            for (i in 0 until arr.length()) {
                if (n >= WINDOW) break
                try {
                    val o = arr.getJSONObject(i)
                    val ts = o.optLong("ts", 0)
                    if (ts <= cur) continue
                    val id = o.optString("id")
                    val code = Logic.freeCode(id, used)
                    val `in` = Intent(c, NotifReceiver::class.java).apply {
                        putExtra("id", code)
                        putExtra("sid", id)
                        putExtra("ts", ts)
                        putExtra("ch", o.optString("ch", "dates"))
                        putExtra("title", o.optString("title", ""))
                        putExtra("body", o.optString("body", ""))
                    }
                    val pi = PendingIntent.getBroadcast(c, code, `in`, flags())
                    if (!setAt(am, ts, pi)) {
                        ok = false
                        break
                    }
                    now.add("$code|$ts")
                    n++
                } catch (_e: Exception) {
                    ok = false
                    Store.log(_e)
                }
            }
            val h = Intent(c, NotifReceiver::class.java).apply { putExtra("hb", true) }
            val hp = PendingIntent.getBroadcast(c, HB_CODE, h, flags())
            if (n > 0 || Live.on(c) || LockService.enabled(c)) {
                // Heartbeat aniq vaqt talab qilmaydi: noaniq signal batareyani tejaydi.
                if (Build.VERSION.SDK_INT >= 23) am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, cur + HB_MS, hp)
                else am.set(AlarmManager.RTC_WAKEUP, cur + HB_MS, hp)
            } else am.cancel(hp)
        } catch (_e: Exception) {
            ok = false
            Store.log(_e)
        }
        try {
            p(c).edit().putStringSet(NCODES, now).apply()
        } catch (_e: Exception) { Store.log(_e) }
        try {
            Live.refresh(c)
        } catch (_e: Throwable) { Store.log(_e) }
        KeepService.ensure(c)
        LockService.ensure(c)
        return ok
    }

    @JvmStatic
    @JvmOverloads
    @Synchronized
    fun fireDue(c: Context, allowStale: Boolean = false) {
        try {
            val sp = p(c)
            val arr = pending(sp)
            val cur = System.currentTimeMillis()
            val items = ArrayList<JSONObject>()
            for (i in 0 until arr.length()) {
                try {
                    val o = arr.getJSONObject(i)
                    if (o.optString("id").isEmpty()) continue
                    if (!Notif.canShow(c, o.optString("ch", "dates"))) continue
                    items.add(o)
                } catch (_e: Exception) { Store.log(_e) }
            }
            val plan = Logic.planDue(items, cur, allowStale, CATCHUP_MS, FRESH_MS, MAX_FRESH) { it.optLong("ts", 0) }
            for (d in plan) {
                if (d.show) showDue(c, d.item)
                else claim(c, d.item.optString("id"), d.item.optLong("ts"))
            }
        } catch (_e: Throwable) { Store.log(_e) }
    }

    private fun showDue(c: Context, o: JSONObject) {
        try {
            val id = o.optString("id")
            val ts = o.optLong("ts", 0)
            val ch = o.optString("ch", "dates")
            if (!claim(c, id, ts)) return
            val shown = Notif.show(c, ("n$id").hashCode(), ch, o.optString("title", ""), o.optString("body", ""), ts)
            if (!shown) unclaim(c, id, ts)
        } catch (_e: Throwable) { Store.log(_e) }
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
            val shown = List(a.length()) { a.getString(it) }
            val next = Logic.claim(shown, key, lim, 1500) ?: return false
            val b = JSONArray()
            for (s in next) b.put(s)
            sp.edit().putString(SHOWN, b.toString()).apply()
        } catch (_e: Exception) { Store.log(_e) }
        return true
    }

    /** Ko'rsatib bo'lmasa belgini qaytarib oladi: keyingi heartbeat qayta urinadi. */
    @Synchronized
    @JvmStatic
    fun unclaim(c: Context, id: String?, ts: Long) {
        if (id.isNullOrEmpty()) return
        try {
            val sp = p(c)
            val a = JSONArray(sp.getString(SHOWN, "[]") ?: "[]")
            val b = JSONArray()
            for (i in 0 until a.length()) if (a.getString(i) != "$id|$ts") b.put(a.getString(i))
            sp.edit().putString(SHOWN, b.toString()).apply()
        } catch (_e: Exception) { log(_e) }
    }

    @JvmStatic
    fun saveWidget(c: Context, json: String) {
        p(c).edit().putString(WID, json).apply()
        TrackerWidget.updateAll(c)
    }
}
