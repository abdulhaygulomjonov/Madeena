package uz.sanalar.app

import android.app.KeyguardManager
import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.os.Vibrator
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager

/**
 * Zikr rejimi: "Ovozni oshirish" tugmasi 3 marta tez bosilsa butun ekran qora, eng past
 * yorug'likdagi oynaga aylanadi. Istalgan joyga tegilsa zikr sanaladi. Yana 3 marta
 * bosilsa oyna yopiladi. Hisob Store'da turadi va Zikr ekani ochilganda ilovaga olinadi.
 *
 * Faqat foydalanuvchi sozlamalarda yoqsa ishlaydi. Tugma bosishlaridan boshqa hech narsa
 * o'qilmaydi va saqlanmaydi.
 */
object ZikrVol {
    private const val K_ON = "zk_vol_on"
    private const val K_PEND = "zk_pending"
    private const val NEED = 3
    private const val WINDOW_MS = 650L

    private val hd = Handler(Looper.getMainLooper())

    private val counter = Rules.PressCounter(NEED, WINDOW_MS)
    private var eatUp = false
    private var vMusic = -1
    private var vRing = -1

    private var view: View? = null
    private var wasLocked = false

    @JvmStatic
    fun enabled(c: Context): Boolean = try {
        Store.p(c).getBoolean(K_ON, false)
    } catch (_: Throwable) {
        false
    }

    @JvmStatic
    fun setEnabled(c: Context, on: Boolean) {
        try {
            Store.p(c).edit().putBoolean(K_ON, on).apply()
        } catch (_e: Throwable) { Store.log(_e) }
        if (!on) {
            val s = AssistService.INST ?: return
            hd.post { hide(s, false) }
        }
    }

    /** Oynada sanalgan, hali ilovaga olinmagan zikr soni. Olingach nolga tushadi. */
    @JvmStatic
    @Synchronized
    fun take(c: Context): Int = try {
        val p = Store.p(c)
        val n = p.getInt(K_PEND, 0)
        if (n > 0) p.edit().putInt(K_PEND, 0).apply()
        n
    } catch (_: Throwable) {
        0
    }

    @Synchronized
    private fun addOne(c: Context) {
        try {
            val p = Store.p(c)
            p.edit().putInt(K_PEND, p.getInt(K_PEND, 0) + 1).apply()
        } catch (_e: Throwable) { Store.log(_e) }
    }

    /** AssistService.onKeyEvent'dan chaqiriladi. true = tugma ushlab qolindi. */
    @JvmStatic
    fun onKey(s: AssistService, e: KeyEvent): Boolean {
        if (e.keyCode != KeyEvent.KEYCODE_VOLUME_UP) return false
        val showing = view != null
        if (!showing && !enabled(s)) return false

        if (e.action == KeyEvent.ACTION_UP) {
            val r = eatUp || showing
            eatUp = false
            return r
        }
        if (e.action != KeyEvent.ACTION_DOWN) return false
        if (e.repeatCount > 0) return showing || eatUp

        val now = SystemClock.uptimeMillis()
        if (counter.startsSeries(now)) snapVolume(s)

        if (counter.press(now)) {
            eatUp = true
            val wasShowing = showing
            hd.post {
                if (wasShowing) hide(s, true) else show(s)
            }
            if (!wasShowing) restoreVolume(s)
            return true
        }
        // Oyna ochiq bo'lsa ovoz o'zgarmasligi uchun tugma ushlab qolinadi.
        if (showing) {
            eatUp = true
            return true
        }
        return false
    }

    private fun audio(c: Context) = c.getSystemService(Context.AUDIO_SERVICE) as AudioManager

    private fun snapVolume(c: Context) {
        try {
            val a = audio(c)
            vMusic = a.getStreamVolume(AudioManager.STREAM_MUSIC)
            vRing = a.getStreamVolume(AudioManager.STREAM_RING)
        } catch (_e: Throwable) { Store.log(_e) }
    }

    /** Birinchi ikki bosish ovozni ko'targan bo'lsa, boshlang'ich darajaga qaytaradi. */
    private fun restoreVolume(c: Context) {
        val a = audio(c)
        try {
            if (vMusic >= 0) a.setStreamVolume(AudioManager.STREAM_MUSIC, vMusic, 0)
        } catch (_e: Throwable) { Store.log(_e) }
        try {
            if (vRing >= 0) a.setStreamVolume(AudioManager.STREAM_RING, vRing, 0)
        } catch (_e: Throwable) { Store.log(_e) }
    }

    private fun pauseMedia(c: Context) {
        try {
            val a = audio(c)
            if (!a.isMusicActive) return
            a.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN, KeyEvent.KEYCODE_MEDIA_PAUSE))
            a.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_UP, KeyEvent.KEYCODE_MEDIA_PAUSE))
        } catch (_e: Throwable) { Store.log(_e) }
    }

    @Suppress("DEPRECATION")
    private fun buzz(c: Context) {
        try {
            val v = c.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator ?: return
            if (Build.VERSION.SDK_INT >= 26) {
                v.vibrate(android.os.VibrationEffect.createOneShot(12, android.os.VibrationEffect.DEFAULT_AMPLITUDE))
            } else {
                v.vibrate(12)
            }
        } catch (_e: Throwable) {
            Store.log(_e)
        }
    }

    private var wakeLock: PowerManager.WakeLock? = null

    @Suppress("DEPRECATION")
    private fun show(s: AssistService) {
        if (view != null) return
        try {
            val km = s.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
            wasLocked = km?.isKeyguardLocked == true
            pauseMedia(s)

            val v = object : View(s) {
                override fun onTouchEvent(ev: MotionEvent): Boolean {
                    if (ev.actionMasked == MotionEvent.ACTION_DOWN) {
                        addOne(s)
                        buzz(s)
                    }
                    return true
                }
            }
            v.setBackgroundColor(Color.BLACK)
            v.systemUiVisibility = View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or
                View.SYSTEM_UI_FLAG_FULLSCREEN or
                View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or
                View.SYSTEM_UI_FLAG_LAYOUT_STABLE

            val lp = WindowManager.LayoutParams(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                    WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                    WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
                PixelFormat.OPAQUE
            )
            lp.screenBrightness = 0.01f
            if (Build.VERSION.SDK_INT >= 28) {
                lp.layoutInDisplayCutoutMode =
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
            (s.getSystemService(Context.WINDOW_SERVICE) as WindowManager).addView(v, lp)
            view = v

            // Ekran o'chiq bo'lsa uyg'otadi (qisqa, o'zi bo'shaydi).
            val pm = s.getSystemService(Context.POWER_SERVICE) as PowerManager
            val wl = pm.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "madeena:zikr"
            )
            wl.setReferenceCounted(false)
            wl.acquire(3000L)
            wakeLock = wl
        } catch (_e: Throwable) {
            Store.log(_e)
            view = null
        }
    }

    /** Oynani yopadi. goHome = qulf bo'lmagan telefonda Bosh ekranga qaytaradi. */
    @JvmStatic
    fun hide(s: AssistService, goHome: Boolean) {
        try {
            wakeLock?.let { if (it.isHeld) it.release() }
        } catch (_e: Throwable) {
            Store.log(_e)
        } finally {
            wakeLock = null
        }
        val v = view ?: return
        view = null
        try {
            (s.getSystemService(Context.WINDOW_SERVICE) as WindowManager).removeViewImmediate(v)
        } catch (_e: Throwable) { Store.log(_e) }
        MainActivity.emitGlobalEvent("zkPoll")
        if (goHome && !wasLocked) {
            try {
                s.performGlobalAction(android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_HOME)
            } catch (_e: Throwable) { Store.log(_e) }
        }
    }
}
