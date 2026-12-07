package uz.sanalar.app

import android.app.AlertDialog
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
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
        const val RQ_SOUND = 4711
        const val CHANNEL = "uz.sanalar.app/native"
        const val EVENT_CHANNEL = "uz.sanalar.app/native_events"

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
            } catch (_: Throwable) {
            }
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
        } catch (_: Throwable) {
        }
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
        } catch (_: Throwable) {
        }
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
            } catch (_: Throwable) {
            }
            old?.uncaughtException(t, e)
        }
        super.onCreate(savedInstanceState)
        HOME = isHomeIntent(intent)
        astIntent(intent)
        try {
            val last = cp.getString("last", null)
            if (last != null) {
                cp.edit().remove("last").apply()
                AlertDialog.Builder(this)
                    .setTitle("Xato (skrinshot oling)")
                    .setMessage(last)
                    .setPositiveButton("OK", null)
                    .show()
            }
        } catch (_: Throwable) {
        }

        Notif.channels(this)
        try {
            window.setWindowAnimations(R.style.LauncherNoAnim)
        } catch (_: Throwable) {
        }
        try {
            if (Build.VERSION.SDK_INT >= 28) {
                val lp = window.attributes
                lp.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
                window.attributes = lp
            }
        } catch (_: Throwable) {
        }
        INST = WeakReference(this)
        lkRegister()
        Store.scheduleNotifs(this)
    }

    override fun onResume() {
        super.onResume()
        lkSync()
        try {
            Blk.purgeOld(this)
        } catch (_: Throwable) {
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == GAuth.REQ_PICK) {
            GAuth.onPick(this, resultCode, data)
            return
        }
        if (requestCode == GAuth.REQ) {
            GAuth.onResult(this, resultCode, data)
            return
        }
        if (requestCode == RQ_SOUND) {
            if (resultCode == RESULT_OK && data?.data != null) {
                importSound(data.data!!)
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun importSound(u: android.net.Uri) {
        Thread {
            var name = "Musiqa"
            try {
                contentResolver.query(u, null, null, null, null)?.use { c ->
                    if (c.moveToFirst()) {
                        val i = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        if (i >= 0 && c.getString(i) != null) name = c.getString(i)
                    }
                }
            } catch (_: Exception) {
            }
            var ok = false
            val tmp = File(filesDir, "alarm_sound.tmp")
            try {
                contentResolver.openInputStream(u)?.use { input ->
                    FileOutputStream(tmp).use { out ->
                        val b = ByteArray(65536)
                        var n: Int
                        var tot = 0L
                        while (input.read(b).also { n = it } > 0) {
                            out.write(b, 0, n)
                            tot += n
                            if (tot > 40L * 1024 * 1024) throw IOException("juda katta")
                        }
                        ok = tot > 0
                    }
                }
            } catch (_: Exception) {
                ok = false
            }
            if (ok) {
                val f = Store.sndFile(this)
                f.delete()
                ok = tmp.renameTo(f)
                if (ok) Store.p(this).edit().putString(Store.SNDN, name).apply()
            } else {
                tmp.delete()
            }
            val finalOk = ok
            val finalName = name
            runOnUiThread {
                emitEvent("onSoundPicked", mapOf("name" to finalName, "ok" to finalOk))
            }
        }.start()
    }

    override fun onStart() {
        super.onStart()
        lkVis = true
    }

    override fun onPause() {
        emitEvent("vaultFlush")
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
        } catch (_: Throwable) {
        }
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
            } catch (_: Throwable) {
            }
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
        } catch (_: Throwable) {
        }
    }

    fun lkUnlocked() {
        emitEvent("lkSync", mapOf("locked" to false))
    }

    private fun lkOff() {
        try {
            if (!(lkVis || System.currentTimeMillis() - lkStopAt < 1500)) return
            lkSync(true)
        } catch (_: Throwable) {
        }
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
        } catch (_: Throwable) {
        }
    }
}
