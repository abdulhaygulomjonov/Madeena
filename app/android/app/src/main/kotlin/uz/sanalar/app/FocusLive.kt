package uz.sanalar.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject

/**
 * Fokus taymeri uchun jonli bildirishnoma. Android 16+ da "promoted ongoing" so'raladi:
 * tizim qo'llasa, ilovadan chiqilganda tepada taymer kapsulasi ko'rinadi.
 */
object FocusLive {
    private const val ID = 7003
    private const val CODE = 7773

    private const val CH = "focus2"
    private const val STATE = "focus_live"
    private const val QUEUE = "focus_queue"

    /** Tugmalar navbatini Dart'ga beradi va tozalaydi. */
    @Synchronized
    fun take(c: Context): String {
        val q = Store.p(c).getString(QUEUE, "[]") ?: "[]"
        Store.p(c).edit().remove(QUEUE).apply()
        return q
    }

    /** Bildirishnoma tugmasi: darhol yangilaydi, amalni Dart uchun navbatga yozadi. */
    @Synchronized
    fun act(c: Context, act: String) {
        try {
            val o = JSONObject(Store.p(c).getString(STATE, "{}") ?: "{}")
            if (!o.optBoolean("on")) return
            val now = System.currentTimeMillis()
            val q = JSONArray(Store.p(c).getString(QUEUE, "[]"))
            q.put(JSONObject().put("a", act).put("t", now))
            Store.p(c).edit().putString(QUEUE, q.toString()).apply()
            val sw = o.optBoolean("sw")
            if (act == "stop") {
                o.put("on", false)
            } else if (o.optBoolean("paused")) {
                val ms = o.optLong("secs") * 1000
                o.put("at", if (sw) now - ms else now + ms).put("paused", false)
            } else {
                val ms = if (sw) now - o.optLong("at") else o.optLong("at") - now
                o.put("secs", (ms + 500) / 1000).put("paused", true)
            }
            sync(c, o.toString())
            MainActivity.emitGlobalEvent("focusAct")
        } catch (e: Throwable) {
            Store.log(e)
        }
    }

    private fun button(c: Context, act: String, code: Int): PendingIntent =
        PendingIntent.getBroadcast(
            c, code, Intent(c, FocusReceiver::class.java).putExtra("act", act), Store.flags()
        )

    private const val END = "focus_end"

    /** Vaqt tugaganda ovoz chalish uchun budilnik (ilova fonda bo'lsa ham). */
    private fun alarm(c: Context, o: JSONObject) {
        val am = Store.am(c)
        val pi = button(c, "ring", CODE + 3)
        val on = o.optBoolean("on")
        val at = o.optLong("at")
        val now = System.currentTimeMillis()
        if (on && !o.optBoolean("paused") && !o.optBoolean("sw") && o.optBoolean("snd", true) && at > now) {
            Store.p(c).edit().putLong(END, at).apply()
            if (Build.VERSION.SDK_INT >= 31 && !am.canScheduleExactAlarms()) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } else if (Build.VERSION.SDK_INT >= 23) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } else {
                am.setExact(AlarmManager.RTC_WAKEUP, at, pi)
            }
        } else if (on || Store.p(c).getLong(END, 0) - now > 2000) {
            // Vaqt o'zi tugaganda Dart ham "off" yuboradi: bunda budilnik o'chirilmaydi.
            am.cancel(pi)
            Store.p(c).edit().remove(END).apply()
        }
    }

    private fun channel(nm: NotificationManager) {
        if (Build.VERSION.SDK_INT < 26) return
        nm.deleteNotificationChannel("focus")
        val ch = NotificationChannel(CH, "Fokus taymeri", NotificationManager.IMPORTANCE_DEFAULT)
        ch.setSound(null, null)
        ch.enableVibration(false)
        ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        nm.createNotificationChannel(ch)
    }

    fun sync(c: Context, json: String?) {
        try {
            Store.p(c).edit().putString(STATE, json ?: "{}").apply()
            val nm = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val o = JSONObject(json ?: "{}")
            alarm(c, o)
            val now = System.currentTimeMillis()
            val sw = o.optBoolean("sw")
            val paused = o.optBoolean("paused")
            val at = o.optLong("at")
            if (!o.optBoolean("on") || (!sw && !paused && at <= now)) {
                nm.cancel(ID)
                return
            }
            channel(nm)
            if (!Notif.canShow(c, CH)) return
            val open = PendingIntent.getActivity(c, CODE, Intent(c, MainActivity::class.java), Store.flags())
            val b = Notif.builder(c, CH)
            Notif.brand(c, b)
                .setContentTitle(if (o.optBoolean("brk")) "Tanaffus" else "Fokus")
                .setContentIntent(open)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setCategory(Notification.CATEGORY_PROGRESS)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
            if (paused) {
                val s = o.optLong("secs")
                val time = String.format("%02d:%02d", s / 60, s % 60)
                b.setContentText("Pauza · $time").setShowWhen(false)
                if (Build.VERSION.SDK_INT >= 36) b.setShortCriticalText(time)
            } else {
                b.setWhen(at).setShowWhen(true).setUsesChronometer(true)
                if (Build.VERSION.SDK_INT >= 24) b.setChronometerCountDown(!sw)
                // Ilova fonda to'xtab qolsa ham, vaqt tugaganda bildirishnoma o'chadi.
                if (!sw && Build.VERSION.SDK_INT >= 26) b.setTimeoutAfter(at - now)
            }
            val pause = button(c, "toggle", CODE + 1)
            val stop = button(c, "stop", CODE + 2)
            if (Build.VERSION.SDK_INT >= 36) {
                // Tepadagi kapsula faqat standart ko'rinishda ishlaydi.
                @Suppress("DEPRECATION")
                b.addAction(0, if (paused) "Davom" else "Pauza", pause)
                @Suppress("DEPRECATION")
                b.addAction(0, if (sw) "Tugatish" else "Bekor qilish", stop)
                b.extras.putBoolean("android.requestPromotedOngoing", true)
            } else if (Build.VERSION.SDK_INT >= 24) {
                val v = RemoteViews(c.packageName, R.layout.focus_live)
                v.setTextViewText(R.id.fl_label, if (o.optBoolean("brk")) "Tanaffus" else "Fokus")
                if (paused) {
                    val s = o.optLong("secs")
                    v.setViewVisibility(R.id.fl_chr, View.GONE)
                    v.setViewVisibility(R.id.fl_time, View.VISIBLE)
                    v.setTextViewText(R.id.fl_time, String.format("%02d:%02d", s / 60, s % 60))
                } else {
                    v.setChronometer(R.id.fl_chr, SystemClock.elapsedRealtime() + (at - now), null, true)
                    v.setChronometerCountDown(R.id.fl_chr, !sw)
                }
                v.setTextViewText(R.id.fl_pause, if (paused) "▶" else "❚❚")
                v.setOnClickPendingIntent(R.id.fl_pause, pause)
                v.setOnClickPendingIntent(R.id.fl_stop, stop)
                b.setStyle(Notification.DecoratedCustomViewStyle())
                b.setCustomContentView(v)
                b.setCustomBigContentView(v)
                b.setShowWhen(false)
            }
            nm.notify(ID, b.build())
        } catch (e: Throwable) {
            Store.log(e)
        }
    }
}
