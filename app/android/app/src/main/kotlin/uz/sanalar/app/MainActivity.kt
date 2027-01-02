package uz.sanalar.app

import android.app.AlertDialog
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ApplicationInfo
import android.util.Log
import android.os.Build
import android.os.Bundle
import android.provider.OpenableColumns
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.io.PrintWriter
import java.io.StringWriter
import java.lang.ref.WeakReference

class MainActivity : FlutterFragmentActivity() {
    companion object {
        const val CHANNEL = "uz.sanalar.app/native"
        const val EVENT_CHANNEL = "uz.sanalar.app/native_events"
        const val REQ_DEVICE_AUTH = 4711

        @JvmField
        var HOME = false

        @JvmField
        var INST: WeakReference<MainActivity>? = null

        @JvmStatic
        fun emitGlobalEvent(type: String, data: Map<String, Any?> = emptyMap()) {
            try {
                val m = INST?.get()
                if (m == null || m.isFinishing) return
                m.runOnUiThread { m.emitEvent(type, data) }
            } catch (_e: Throwable) { Store.log(_e) }
        }

        @JvmStatic
        fun isHomeIntent(i: Intent?): Boolean {
            return i != null && Intent.ACTION_MAIN == i.action && i.hasCategory(Intent.CATEGORY_HOME)
        }
    }

    private var api: NativeApi? = null
    private var eventSink: EventChannel.EventSink? = null
    private var lkVis = false
    private var lkStopAt: Long = 0
    private var lkRcv: BroadcastReceiver? = null

    fun emitEvent(type: String, data: Map<String, Any?> = emptyMap()) {
        try {
            val payload = HashMap<String, Any?>(data)
            payload["type"] = type
            eventSink?.success(payload)
        } catch (_e: Throwable) { Store.log(_e) }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val nativeApi = NativeApi(this)
        api = nativeApi
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler(nativeApi)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })
    }

    private fun astIntent(i: Intent?) {
        try {
            if (i == null) return
            val k = i.getStringExtra("ast") ?: return
            i.removeExtra("ast")
            FloatBtn.pending = k
            emitEvent("astPoll")
        } catch (_e: Throwable) { Store.log(_e) }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        @Suppress("DEPRECATION")
        overridePendingTransition(0, 0)
        astIntent(intent)
        if (isHomeIntent(intent)) {
            HOME = true
            emitEvent("hmHome")
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        val cp = getSharedPreferences("crashlog", MODE_PRIVATE)
        val old = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { t, e ->
            try {
                val sw = StringWriter()
                e.printStackTrace(PrintWriter(sw))
                val x = sw.toString()
                cp.edit().putString("last", if (x.length > 3000) x.substring(0, 3000) else x).commit()
            } catch (_e: Throwable) { Store.log(_e) }
            old?.uncaughtException(t, e)
        }
        super.onCreate(savedInstanceState)
        // Skrinshotga ruxsat bor. Android 13+ da oxirgi ilovalar ro'yxatida mazmun ko'rinmaydi.
        if (android.os.Build.VERSION.SDK_INT >= 33) setRecentsScreenshotEnabled(false)
        HOME = isHomeIntent(intent)
        astIntent(intent)
        try {
            val last = cp.getString("last", null)
            if (last != null) {
                cp.edit().remove("last").apply()
                Log.e("MadeenaCrash", last)
                val isDebug = (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
                AlertDialog.Builder(this)
                    .setTitle(if (isDebug) "Xato (Debug)" else "Kutilmagan xatolik")
                    .setMessage(
                        if (isDebug) last
                        else "Ilova avvalgi ochilishda kutilmaganda to'xtadi. Ma'lumotlaringiz saqlangan."
                    )
                    .setPositiveButton("OK", null)
                    .show()
            }
        } catch (_e: Throwable) { Store.log(_e) }

        Store.firstRun(this)
        Notif.channels(this)
        try {
            window.setWindowAnimations(R.style.LauncherNoAnim)
        } catch (_e: Throwable) { Store.log(_e) }
        try {
            if (Build.VERSION.SDK_INT >= 28) {
                val lp = window.attributes
                lp.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
                window.attributes = lp
            }
        } catch (_e: Throwable) { Store.log(_e) }
        INST = WeakReference(this)
        lkRegister()
        Store.scheduleNotifs(this)
    }

    override fun onResume() {
        super.onResume()
        lkSync()
        try {
            Store.cleanLegacy(this)
        } catch (_e: Throwable) { Store.log(_e) }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQ_DEVICE_AUTH) {
            api?.onDevAuthResult(resultCode == RESULT_OK)
            return
        }
        if (requestCode == GAuth.REQ_PICK) {
            GAuth.onPickResult(this, resultCode, data)
            return
        }
        if (requestCode == GAuth.REQ_SYSTEM_PICK) {
            GAuth.onSystemPickResult(this, resultCode, data)
            return
        }
        if (requestCode == GAuth.REQ) {
            GAuth.onResult(this, resultCode, data)
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onStart() {
        super.onStart()
        lkVis = true
    }

    override fun onPause() {
        super.onPause()
    }

    override fun onStop() {
        super.onStop()
        lkVis = false
        lkStopAt = System.currentTimeMillis()
    }

    override fun onDestroy() {
        try {
            lkRcv?.let { unregisterReceiver(it) }
        } catch (_e: Throwable) { Store.log(_e) }
        super.onDestroy()
    }

    @Suppress("DEPRECATION")
    fun lkWin(on: Boolean) {
        runOnUiThread {
            try {
                if (Build.VERSION.SDK_INT >= 27) {
                    setShowWhenLocked(on)
                } else if (on) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED)
                }
            } catch (_e: Throwable) { Store.log(_e) }
        }
    }

    private fun lkLocked(): Boolean {
        return try {
            val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
            km != null && km.isKeyguardLocked
        } catch (_: Throwable) {
            false
        }
    }

    fun lkSync(locked: Boolean = lkLocked()) {
        try {
            val a = api
            if (a == null || !a.homeDefault()) {
                lkWin(false)
                return
            }
            emitEvent("lkSync", mapOf("locked" to locked))
        } catch (_e: Throwable) { Store.log(_e) }
    }

    fun lkUnlocked() {
        emitEvent("lkSync", mapOf("locked" to false))
    }

    private fun lkOff() {
        try {
            if (!(lkVis || System.currentTimeMillis() - lkStopAt < 1500)) return
            lkSync(true)
        } catch (_e: Throwable) { Store.log(_e) }
    }

    private fun lkRegister() {
        try {
            lkRcv = object : BroadcastReceiver() {
                override fun onReceive(c: Context, i: Intent?) {
                    val ac = i?.action
                    if (Intent.ACTION_SCREEN_OFF == ac) lkOff()
                    else if (Intent.ACTION_USER_PRESENT == ac) lkUnlocked()
                }
            }
            val f = IntentFilter().apply {
                addAction(Intent.ACTION_SCREEN_OFF)
                addAction(Intent.ACTION_USER_PRESENT)
            }
            if (Build.VERSION.SDK_INT >= 33) registerReceiver(lkRcv, f, Context.RECEIVER_NOT_EXPORTED)
            else registerReceiver(lkRcv, f)
        } catch (_e: Throwable) { Store.log(_e) }
    }
}
