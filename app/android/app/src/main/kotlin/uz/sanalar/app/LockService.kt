package uz.sanalar.app

import android.app.KeyguardManager
import android.app.Notification
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper

class LockService : Service() {
    companion object {
        const val NID = 7791

        @Volatile
        @JvmField
        var running = false

        @JvmStatic
        fun enabled(c: Context): Boolean {
            return try {
                Store.p(c).getBoolean("lockscr", false)
            } catch (_: Throwable) {
                false
            }
        }

        @JvmStatic
        fun setEnabled(c: Context, on: Boolean) {
            try {
                Store.p(c).edit().putBoolean("lockscr", on).commit()
            } catch (_e: Throwable) { Store.log(_e) }
            ensure(c)
        }

        @JvmStatic
        fun ensure(c: Context) {
            try {
                val a = c.applicationContext ?: c
                if (enabled(a)) {
                    if (running) return
                    val i = Intent(a, LockService::class.java)
                    if (Build.VERSION.SDK_INT >= 26) a.startForegroundService(i)
                    else a.startService(i)
                } else if (running) {
                    a.stopService(Intent(a, LockService::class.java))
                }
            } catch (_e: Throwable) { Store.log(_e) }
        }

        @JvmStatic
        fun resync(c: Context) {
            try {
                if (!running || !enabled(c)) return
                val a = c.applicationContext ?: c
                val i = Intent(a, LockService::class.java)
                if (Build.VERSION.SDK_INT >= 26) a.startForegroundService(i)
                else a.startService(i)
            } catch (_e: Throwable) { Store.log(_e) }
        }

        @JvmStatic
        fun preview(c: Context) {
            start(c, true)
        }

        private fun busy(c: Context): Boolean {
            return try {
                val am = c.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                am != null && am.mode != AudioManager.MODE_NORMAL
            } catch (_: Throwable) {
                false
            }
        }

        @JvmStatic
        fun start(c: Context, force: Boolean) {
            try {
                if (!force) {
                    if (!enabled(c) || (LockScreenActivity.showing && LockScreenActivity.resumed) || busy(c)) return
                    val km = c.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
                    if (km == null || !km.isKeyguardLocked) return
                }
                val i = Intent(c, LockScreenActivity::class.java).apply {
                    addFlags(
                        Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_SINGLE_TOP or
                            Intent.FLAG_ACTIVITY_CLEAR_TOP or
                            Intent.FLAG_ACTIVITY_NO_ANIMATION
                    )
                }
                c.startActivity(i)
            } catch (_e: Throwable) { Store.log(_e) }
        }

        @JvmStatic
        fun bringFront(c: Context) {
            try {
                if (!enabled(c) || busy(c)) return
                if (LockScreenActivity.showing && LockScreenActivity.resumed) return
                val km = c.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
                if (km == null || !km.isKeyguardLocked) return
                val i = Intent(c, LockScreenActivity::class.java).apply {
                    addFlags(
                        Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_SINGLE_TOP or
                            Intent.FLAG_ACTIVITY_CLEAR_TOP or
                            Intent.FLAG_ACTIVITY_NO_ANIMATION
                    )
                }
                c.startActivity(i)
            } catch (_e: Throwable) { Store.log(_e) }
        }
    }

    private var rcv: BroadcastReceiver? = null
    private var usingLive = false
    private var step = 0

    // Ekran holati o'zgargach bir necha marta tekshiramiz (jami ~5 soniya) va to'xtaymiz.
    private val waits = longArrayOf(0L, 200L, 600L, 1500L, 3000L)
    private val watchR = object : Runnable {
        override fun run() {
            try {
                if (!enabled(this@LockService)) return
                // start() o'zi qulf holatini va ekran ochiqligini tekshiradi
                start(this@LockService, false)
                step++
                if (step < waits.size) h.postDelayed(this, waits[step])
            } catch (_e: Throwable) { Store.log(_e) }
        }
    }

    private fun watch(c: Context) {
        step = 0
        h.removeCallbacks(watchR)
        h.post(watchR)
    }
    private val h = Handler(Looper.getMainLooper())

    override fun onCreate() {
        super.onCreate()
        running = true
        rcv = object : BroadcastReceiver() {
            override fun onReceive(c: Context, i: Intent?) {
                val a = i?.action
                if (Intent.ACTION_SCREEN_ON == a || Intent.ACTION_SCREEN_OFF == a) {
                    // Ekran tez-tez yonib-o'chsa ham har safar qaytadan kuzatuvni boshlaymiz
                    watch(c)
                }
            }
        }
        val f = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_SCREEN_OFF)
        }
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(rcv, f, Context.RECEIVER_NOT_EXPORTED)
        else registerReceiver(rcv, f)
    }

    @Suppress("DEPRECATION")
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (!enabled(this)) {
            stopSelf()
            return START_NOT_STICKY
        }
        try {
            Notif.channels(this)
            var n: Notification? = null
            var nid = NID
            usingLive = false
            try {
                if (Live.on(this) && Notif.canShow(this, "live")) {
                    Live.refresh(this)
                    n = Live.last
                    if (n != null) {
                        nid = Live.ID
                        usingLive = true
                    }
                }
            } catch (_e: Throwable) { Store.log(_e) }
            if (n == null) {
                val pi = PendingIntent.getActivity(this, 4, Intent(this, MainActivity::class.java), Store.flags())
                val b = Notif.builder(this, "keep")
                b.setSmallIcon(R.drawable.ic_stat)
                    .setContentTitle("Qulf ekrani Timeline yoniq")
                    .setContentText("Fonda ishlash uchun kerak")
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
        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // Ilova so'nggi ilovalardan o'chirilganda xizmat qayta tiklanishini ta'minlaymiz
        try {
            Store.scheduleNotifs(this, true, false)
        } catch (_e: Throwable) { Store.log(_e) }
        super.onTaskRemoved(rootIntent)
    }

    @Suppress("DEPRECATION")
    override fun onDestroy() {
        running = false
        try {
            h.removeCallbacks(watchR)
            rcv?.let { unregisterReceiver(it) }
        } catch (_e: Throwable) { Store.log(_e) }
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
