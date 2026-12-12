package uz.sanalar.app

import android.app.Notification
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder

class KeepService : Service() {
    companion object {
        const val NID = 7790

        @Volatile
        @JvmField
        var running = false

        @JvmStatic
        fun ensure(c: Context) {
            try {
                val a = c.applicationContext ?: c
                val want = wanted(a)
                if (want) {
                    if (running) return
                    val i = Intent(a, KeepService::class.java)
                    if (Build.VERSION.SDK_INT >= 26) a.startForegroundService(i)
                    else a.startService(i)
                } else if (running) {
                    a.stopService(Intent(a, KeepService::class.java))
                }
            } catch (_e: Throwable) { Store.log(_e) }
        }

        @JvmStatic
        fun enabled(c: Context): Boolean {
            return try {
                Store.p(c).getBoolean("keep", true)
            } catch (_: Throwable) {
                true
            }
        }

        @JvmStatic
        fun setEnabled(c: Context, on: Boolean) {
            try {
                Store.p(c).edit().putBoolean("keep", on).apply()
            } catch (_e: Throwable) { Store.log(_e) }
            ensure(c)
        }

        private fun wanted(c: Context): Boolean {
            if (!enabled(c)) return false
            return try {
                Live.on(c) && Notif.canShow(c, "live")
            } catch (_: Throwable) {
                false
            }
        }
    }

    private var usingLive = false

    override fun onCreate() {
        super.onCreate()
        running = true
    }

    @Suppress("DEPRECATION")
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            Notif.channels(this)
            var n: Notification? = null
            var nid = NID
            try {
                Live.refresh(this)
                n = Live.last
                if (n != null) {
                    nid = Live.ID
                    usingLive = true
                }
            } catch (_e: Throwable) { Store.log(_e) }
            if (n == null) {
                val pi = PendingIntent.getActivity(this, 3, Intent(this, MainActivity::class.java), Store.flags())
                val b = Notif.builder(this, "keep")
                b.setSmallIcon(R.drawable.ic_stat)
                    .setContentIntent(pi)
                    .setVisibility(Notification.VISIBILITY_SECRET)
                    .setOngoing(true)
                    .setShowWhen(false)
                if (Build.VERSION.SDK_INT < 26) b.setPriority(Notification.PRIORITY_MIN)
                n = b.build()
            }
            if (Build.VERSION.SDK_INT >= 34) startForeground(nid, n, android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
            else startForeground(nid, n)
        } catch (_: Throwable) {
            running = false
            stopSelf()
            return START_NOT_STICKY
        }
        try {
            Store.scheduleNotifs(this, true, false)
        } catch (_e: Throwable) { Store.log(_e) }
        if (!usingLive || !wanted(this)) {
            stopSelf()
            return START_NOT_STICKY
        }
        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        try {
            Store.scheduleNotifs(this, true, false)
        } catch (_e: Throwable) { Store.log(_e) }
        super.onTaskRemoved(rootIntent)
    }

    @Suppress("DEPRECATION")
    override fun onDestroy() {
        running = false
        try {
            if (usingLive && Live.on(this)) {
                if (Build.VERSION.SDK_INT >= 24) stopForeground(STOP_FOREGROUND_DETACH)
                else stopForeground(false)
            }
        } catch (_e: Throwable) { Store.log(_e) }
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
