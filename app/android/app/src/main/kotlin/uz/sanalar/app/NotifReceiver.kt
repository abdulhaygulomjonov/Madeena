package uz.sanalar.app

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * (1) Rejalashtirilgan bildirishnomani ko'rsatish, (2) "10 daqiqadan keyin" tugmasi,
 * (3) har 20 daqiqada "yurak urishi".
 */
class NotifReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent?) {
        if (i == null) return
        try {
            if (i.getBooleanExtra("live", false)) return
            if (i.getBooleanExtra("hb", false)) {
                Store.fireDue(c, true)
                return
            }
            if ("snooze" == i.getStringExtra("act")) {
                snooze(c, i)
                return
            }
            val sid = i.getStringExtra("sid")
            val ts = i.getLongExtra("ts", System.currentTimeMillis())
            val ch = i.getStringExtra("ch")
            if (Notif.canShow(c, ch) && (sid.isNullOrEmpty() || Store.claim(c, sid, ts))) {
                Notif.show(
                    c,
                    i.getIntExtra("id", 1),
                    ch,
                    i.getStringExtra("title"),
                    i.getStringExtra("body"),
                    ts
                )
            }
            Store.fireDue(c)
        } catch (_: Throwable) {
        } finally {
            try {
                Store.scheduleNotifs(c, false, false)
            } catch (_: Throwable) {
            }
        }
    }

    private fun snooze(c: Context, i: Intent) {
        val id = i.getIntExtra("id", 1)
        try {
            (c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(id)
        } catch (_: Throwable) {
        }
        val whenMs = System.currentTimeMillis() + Notif.SNOOZE_MS
        val `in` = Intent(c, NotifReceiver::class.java).apply {
            putExtra("id", id)
            putExtra("ch", i.getStringExtra("ch"))
            putExtra("title", i.getStringExtra("title"))
            putExtra("body", i.getStringExtra("body"))
            putExtra("ts", whenMs)
        }
        val pi = PendingIntent.getBroadcast(c, ("z$id").hashCode(), `in`, Store.flags())
        val am = Store.am(c)
        Store.setExact(am, whenMs, pi, Store.canExact(am))
    }
}
