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
import android.os.PowerManager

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
            } catch (_: Throwable) {
            }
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
            } catch (_: Throwable) {
            }
        }

        @JvmStatic
        fun resync(c: Context) {
            try {
                if (!running || !enabled(c)) return
                val a = c.applicationContext ?: c
                val i = Intent(a, LockService::class.java)
                if (Build.VERSION.SDK_INT >= 26) a.startForegroundService(i)
                else a.startService(i)
            } catch (_: Throwable) {
            }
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
                    if (!enabled(c) || LockScreenActivity.showing || busy(c)) return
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
            } catch (_: Throwable) {
            }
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
            } catch (_: Throwable) {
            }
        }
    }

    private var rcv: BroadcastReceiver? = null
    private var usingLive = false
    private val h = Handler(Looper.getMainLooper())

    override fun onCreate() {
        super.onCreate()
        running = true
        rcv = object : BroadcastReceiver() {
            override fun onReceive(c: Context, i: Intent?) {
                val a = i?.action
                if (Intent.ACTION_SCREEN_ON == a) {
                    // Ba'zi telefonlarda qulf ekrani kechikib ochiladi: urinishlarni uzoqroq davom ettiramiz
                    bringFront(c)
                    for (d in intArrayOf(150, 300, 600, 900, 1400, 2000, 3000)) {
                        h.postDelayed({ bringFront(c) }, d.toLong())
                    }
                } else if (Intent.ACTION_SCREEN_OFF == a) {
                    for (d in intArrayOf(250, 800, 2000, 5500)) {
                        h.postDelayed({
                            try {
                                val pm = c.getSystemService(Context.POWER_SERVICE) as? PowerManager
                                if (pm != null && !pm.isInteractive) start(c, false)
                            } catch (_: Throwable) {
                            }
                        }, d.toLong())
                    }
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
            } catch (_: Throwable) {
            }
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
            if (Build.VERSION.SDK_INT >= 34) startForeground(nid, n, 0x40000000)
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
        } catch (_: Throwable) {
        }
        super.onTaskRemoved(rootIntent)
    }

    @Suppress("DEPRECATION")
    override fun onDestroy() {
        running = false
        try {
            rcv?.let { unregisterReceiver(it) }
        } catch (_: Throwable) {
        }
        try {
            if (usingLive && Live.on(this)) {
                if (Build.VERSION.SDK_INT >= 24) stopForeground(STOP_FOREGROUND_DETACH)
                else stopForeground(false)
            }
        } catch (_: Throwable) {
        }
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
