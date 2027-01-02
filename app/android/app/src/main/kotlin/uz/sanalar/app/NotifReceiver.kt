package uz.sanalar.app

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import org.json.JSONObject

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
                val shown = Notif.show(
                    c,
                    i.getIntExtra("id", 1),
                    ch,
                    i.getStringExtra("title"),
                    i.getStringExtra("body"),
                    ts
                )
                if (!shown) Store.unclaim(c, sid, ts)
            }
            Store.fireDue(c)
        } catch (_e: Throwable) { Store.log(_e) } finally {
            try {
                Store.scheduleNotifs(c, false, false)
            } catch (_e: Throwable) { Store.log(_e) }
        }
    }

    private fun snooze(c: Context, i: Intent) {
        val id = i.getIntExtra("id", 1)
        try {
            (c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(id)
        } catch (_e: Throwable) { Store.log(_e) }
        val whenMs = System.currentTimeMillis() + Notif.SNOOZE_MS
        // Rejalashni onReceive'dagi finally bloki (scheduleNotifs) bajaradi.
        Store.addSnooze(
            c,
            JSONObject()
                .put("id", "snz_${id}_$whenMs")
                .put("ts", whenMs)
                .put("ch", i.getStringExtra("ch") ?: "dates")
                .put("title", i.getStringExtra("title") ?: "")
                .put("body", i.getStringExtra("body") ?: "")
        )
    }
}
