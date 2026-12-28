package uz.sanalar.app

import android.accessibilityservice.AccessibilityService
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.KeyEvent
import android.view.accessibility.AccessibilityEvent

/**
 * Faqat yordamchi tugma (FloatBtn) uchun: boshqa ilovalar ustida tugmani ko'rsatadi,
 * "Bosh ekran", "Oxirgilar" va "Ekranni qulflash" amallarini bajaradi.
 * Ekran matnini o'qimaydi, bosish/surish qilmaydi.
 * Zikr rejimi yoqilgan bo'lsa, faqat "Ovozni oshirish" tugmasi bosilishini sanaydi (ZikrVol).
 */
class AssistService : AccessibilityService() {
    companion object {
        @JvmField
        var INST: AssistService? = null

        @JvmStatic
        fun floatRefresh() {
            val s = INST ?: return
            s.hd.post {
                try {
                    s.fb?.refresh()
                } catch (_e: Throwable) { Store.log(_e) }
            }
        }

        @JvmStatic
        fun lock(): Int {
            val s = INST ?: return 0
            if (Build.VERSION.SDK_INT < 28) return -1
            return try {
                if (s.performGlobalAction(GLOBAL_ACTION_LOCK_SCREEN)) 1 else 0
            } catch (_: Exception) {
                0
            }
        }

        @JvmStatic
        fun recents(): Int {
            val s = INST ?: return 0
            return try {
                if (s.performGlobalAction(GLOBAL_ACTION_RECENTS)) 1 else 0
            } catch (_: Exception) {
                0
            }
        }

        /** Xizmat Maxsus imkoniyatlarda yoqilganmi. */
        @JvmStatic
        fun enabled(c: Context): Boolean {
            try {
                val s = Settings.Secure.getString(
                    c.contentResolver,
                    Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
                ) ?: return false
                val cn = ComponentName(c, AssistService::class.java)
                val full = cn.flattenToString()
                val short = cn.flattenToShortString()
                for (x in s.split(":")) {
                    if (x.equals(full, ignoreCase = true) || x.equals(short, ignoreCase = true)) return true
                }
            } catch (_e: Exception) { Store.log(_e) }
            return false
        }
    }

    private val hd = Handler(Looper.getMainLooper())
    private var fb: FloatBtn? = null

    override fun onServiceConnected() {
        INST = this
        try {
            fb?.stop()
            fb = FloatBtn(this).also { it.start() }
        } catch (_e: Throwable) { Store.log(_e) }
    }

    override fun onAccessibilityEvent(e: AccessibilityEvent?) {
        try {
            if (e != null && e.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
                fb?.windowChanged(e.packageName)
            }
        } catch (_e: Throwable) { Store.log(_e) }
    }

    /** Zikr rejimi: faqat "Ovozni oshirish" tugmasini ko'radi (sozlamalarda yoqilgan bo'lsa). */
    override fun onKeyEvent(e: KeyEvent): Boolean {
        return try {
            ZikrVol.onKey(this, e)
        } catch (_e: Throwable) {
            Store.log(_e)
            false
        }
    }

    override fun onConfigurationChanged(c: Configuration) {
        super.onConfigurationChanged(c)
        try { fb?.reclamp() } catch (_e: Throwable) { Store.log(_e) }
    }

    override fun onUnbind(intent: Intent?): Boolean {
        if (INST === this) INST = null
        try { ZikrVol.hide(this, false) } catch (_e: Throwable) { Store.log(_e) }
        try { fb?.stop() } catch (_e: Throwable) { Store.log(_e) }
        fb = null
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        if (INST === this) INST = null
        try { ZikrVol.hide(this, false) } catch (_e: Throwable) { Store.log(_e) }
        try { fb?.stop() } catch (_e: Throwable) { Store.log(_e) }
        fb = null
        super.onDestroy()
    }

    override fun onInterrupt() {}
}
