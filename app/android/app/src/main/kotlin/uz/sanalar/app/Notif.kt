package uz.sanalar.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Icon
import android.os.Build
import android.widget.FrameLayout
import android.widget.RemoteViews

object Notif {
    const val COLOR = 0xFF7B482B.toInt()
    const val SNOOZE_MS = 10 * 60 * 1000L

    private var iconCache: Bitmap? = null

    private fun ch(nm: NotificationManager, id: String, name: String, imp: Int, sound: Boolean) {
        if (Build.VERSION.SDK_INT < 26) return
        val c = NotificationChannel(id, name, imp).apply {
            setShowBadge(true)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            if (imp >= NotificationManager.IMPORTANCE_DEFAULT) enableVibration(true)
            if (!sound) setSound(null, null)
        }
        nm.createNotificationChannel(c)
    }

    @JvmStatic
    fun channels(c: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val nm = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        ch(nm, "dates", "Sanalar", NotificationManager.IMPORTANCE_HIGH, true)
        ch(nm, "tasks", "Vazifalar", NotificationManager.IMPORTANCE_HIGH, true)
        ch(nm, "prayer", "Namoz vaqtlari", NotificationManager.IMPORTANCE_HIGH, true)
        ch(nm, "virds", "Virdlar", NotificationManager.IMPORTANCE_DEFAULT, true)
        ch(nm, "news", "Yangiliklar", NotificationManager.IMPORTANCE_DEFAULT, true)
        try { nm.deleteNotificationChannel("alarm") } catch (_e: Throwable) { Store.log(_e) }
        ch(nm, "push", "Yangiliklar va e'lonlar", NotificationManager.IMPORTANCE_HIGH, true)
        ch(nm, "memo", "Maxsus bildirishnoma", NotificationManager.IMPORTANCE_HIGH, true)
        ch(nm, "live", "Jonli bildirishnoma", NotificationManager.IMPORTANCE_LOW, false)
        ch(nm, "keep", "Fonda ishlash (eslatmalar uchun)", NotificationManager.IMPORTANCE_MIN, false)
    }

    @JvmStatic
    @Suppress("DEPRECATION")
    fun builder(c: Context, ch: String): Notification.Builder {
        return if (Build.VERSION.SDK_INT >= 26) Notification.Builder(c, ch)
        else Notification.Builder(c)
    }

    @JvmStatic
    fun brand(c: Context, b: Notification.Builder): Notification.Builder {
        b.setSmallIcon(R.drawable.ic_stat)
        return b
    }

    @Synchronized
    @JvmStatic
    fun appIcon(c: Context): Bitmap {
        iconCache?.let { if (!it.isRecycled) return it }
        val d = c.packageManager.getApplicationIcon(c.applicationInfo)
        val s = 128
        val bm = Bitmap.createBitmap(s, s, Bitmap.Config.ARGB_8888)
        val cv = Canvas(bm)
        d.setBounds(0, 0, s, s)
        d.draw(cv)
        iconCache = bm
        return bm
    }

    @JvmStatic
    fun canShow(c: Context, ch: String?): Boolean {
        try {
            val nm = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= 24 && !nm.areNotificationsEnabled()) return false
            if (Build.VERSION.SDK_INT >= 26 && !ch.isNullOrEmpty()) {
                val x = nm.getNotificationChannel(ch)
                if (x != null && x.importance == NotificationManager.IMPORTANCE_NONE) return false
            }
        } catch (_e: Throwable) { Store.log(_e) }
        return true
    }

    private fun dropOld(nm: NotificationManager, keepId: Int) {
        if (Build.VERSION.SDK_INT < 26) return
        try {
            for (s in nm.activeNotifications) {
                if (s.id == keepId) continue
                val cid = s.notification.channelId
                if (cid == "dates" || cid == "tasks" || cid == "virds" || cid == "news" || cid == "memo" || cid == "prayer") {
                    nm.cancel(s.tag, s.id)
                }
            }
        } catch (_e: Throwable) { Store.log(_e) }
    }

    @JvmStatic
    @JvmOverloads
    fun show(
        c: Context,
        id: Int,
        chArg: String?,
        titleArg: String?,
        bodyArg: String?,
        whenMs: Long = System.currentTimeMillis()
    ): Boolean {
        return try {
            channels(c)
            val ch = if (chArg.isNullOrEmpty()) "dates" else chArg
            // Maxsus bildirishnomada sarlavha ("Eslatma") ko'rsatilmaydi: faqat foydalanuvchi yozgan matn chiqadi.
            val title = if (ch == "memo") "" else (titleArg ?: "")
            val body = bodyArg ?: ""
            val pi = PendingIntent.getActivity(c, 2, Intent(c, MainActivity::class.java), Store.flags())
            val b = builder(c, ch)
            brand(c, b)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(Notification.BigTextStyle().bigText(body))
                .setContentIntent(pi)
                .setWhen(whenMs)
                .setShowWhen(true)
                .setAutoCancel(true)
            b.setCategory(Notification.CATEGORY_REMINDER).setVisibility(Notification.VISIBILITY_PUBLIC)
            @Suppress("DEPRECATION")
            if (Build.VERSION.SDK_INT < 26) b.setPriority(Notification.PRIORITY_HIGH).setDefaults(Notification.DEFAULT_ALL)
            if (Build.VERSION.SDK_INT >= 24) {
                try {
                    val mm = ch == "memo"
                    val v = RemoteViews(c.packageName, if (mm) R.layout.memo else R.layout.std)
                    if (mm) {
                        v.setTextViewText(R.id.mm_text, body)
                    } else {
                        v.setTextViewText(R.id.st_title, title)
                        v.setTextViewText(R.id.st_text, body)
                    }
                    v.apply(c, FrameLayout(c))
                    b.setStyle(Notification.DecoratedCustomViewStyle())
                    b.setCustomContentView(v)
                    b.setCustomBigContentView(v)
                } catch (_e: Throwable) { Store.log(_e) }
            }
            if (ch != "memo" && ch != "prayer") {
                val si = Intent(c, NotifReceiver::class.java).apply {
                    putExtra("act", "snooze")
                    putExtra("id", id)
                    putExtra("ch", ch)
                    putExtra("title", title)
                    putExtra("body", body)
                }
                val sp = PendingIntent.getBroadcast(c, id * 31 + 17, si, Store.flags())
                b.addAction(
                    Notification.Action.Builder(
                        Icon.createWithResource(c, R.drawable.ic_stat),
                        "10 daqiqadan keyin",
                        sp
                    ).build()
                )
            }
            val nm = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            dropOld(nm, id)
            nm.notify(id, b.build())
            true
        } catch (_: Throwable) {
            false
        }
    }
}
