package uz.sanalar.app

import uz.sanalar.app.MainActivity.Companion.REQ_DEVICE_AUTH

import android.Manifest
import android.annotation.TargetApi
import android.app.Activity
import android.app.AlarmManager
import android.app.KeyguardManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.WallpaperManager
import android.content.ComponentName
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.LauncherApps
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.Drawable
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.ParcelFileDescriptor
import android.os.PowerManager
import android.os.Process
import android.provider.MediaStore
import android.provider.Settings
import android.util.Base64
import android.view.View
import android.view.WindowManager
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.io.RandomAccessFile
import java.util.Locale

class NativeApi(internal val a: Activity) : MethodChannel.MethodCallHandler {
    internal val icCache = HashMap<String, String>()
    private val bgExec = java.util.concurrent.Executors.newSingleThreadExecutor()
    private val notifExec = java.util.concurrent.Executors.newSingleThreadExecutor()

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "permState" -> result.success(permState())
            "perm" -> { perm(call.argument<String>("which")); result.success(null) }
            "liveSync" -> bgExec.execute {
                try {
                    val r = liveSync(call.argument<String>("json"))
                    a.runOnUiThread { result.success(r) }
                } catch (e: Exception) {
                    Store.log(e)
                    a.runOnUiThread { result.error("native", e.message, null) }
                }
            }
            "focusSync" -> { FocusLive.sync(a, call.argument<String>("json")); result.success(null) }
            "focusTake" -> result.success(FocusLive.take(a))
            "setKeep" -> { setKeep(call.argument<Boolean>("on") ?: false); result.success(null) }
            "getKeep" -> result.success(getKeep())
            "setLockScr" -> { setLockScr(call.argument<Boolean>("on") ?: false); result.success(null) }
            "openSite" -> { openSite(call.argument<String>("url")); result.success(null) }
            "getLockScr" -> result.success(getLockScr())
            "lockScrTest" -> { lockScrTest(); result.success(null) }
            "notifSync" -> {
                val json = call.argument<String>("json") ?: "[]"
                notifExec.execute {
                    val ok = try { notifSync(json) } catch (e: Exception) { Store.log(e); false }
                    a.runOnUiThread { result.success(ok) }
                }
            }
            "tlSync" -> { tlSync(call.argument<String>("json")); result.success(null) }
            "tlQueue" -> result.success(tlQueue())
            "notifTest" -> result.success(notifTest())
            "notifSettings" -> { notifSettings(); result.success(null) }
            "appList" -> bgExec.execute {
                try {
                    val r = appList()
                    a.runOnUiThread { result.success(r) }
                } catch (e: Exception) {
                    Store.log(e)
                    a.runOnUiThread { result.error("native", e.message, null) }
                }
            }
            "appIcon" -> bgExec.execute {
                try {
                    val r = appIcon(call.argument<String>("pkg"))
                    a.runOnUiThread { result.success(r) }
                } catch (e: Exception) {
                    Store.log(e)
                    a.runOnUiThread { result.error("native", e.message, null) }
                }
            }
            "openA11y" -> { openA11y(); result.success(null) }
            "winBg" -> { winBg(call.argument<String>("css") ?: ""); result.success(null) }
            "bar" -> {
                bar(
                    call.argument<String>("top") ?: "#FBF9F4",
                    call.argument<Boolean>("topLight") ?: true,
                    call.argument<String>("bot") ?: "#FBF9F4",
                    call.argument<Boolean>("botLight") ?: true
                )
                result.success(null)
            }
            "isHome" -> result.success(isHome())
            "homeDefault" -> result.success(homeDefault())
            "unlockNow" -> { unlockNow(); result.success(null) }
            "launchApp" -> result.success(launchApp(call.argument<String>("pkg") ?: ""))
            "appInfo" -> { appInfo(call.argument<String>("pkg") ?: ""); result.success(null) }
            "setWall" -> result.success(setWall(call.argument<String>("dataUrl")))
            "homeSet" -> { homeSet(); result.success(null) }
            "shortcuts" -> result.success(shortcuts(call.argument<String>("pkg") ?: ""))
            "startShortcut" -> result.success(startShortcut(call.argument<String>("pkg") ?: "", call.argument<String>("id") ?: ""))
            "lockScreen" -> result.success(lockScreen())
            "openSysLauncher" -> result.success(openSysLauncher())
            "recents" -> result.success(recents())
            "a11yOn" -> result.success(a11yOn())
            "bioAvail" -> result.success(bioAvail())
            "ksSign" -> result.success(ksSign(call.argument<String>("data")))
            "ksHas" -> result.success(ksHas())
            "appCheckToken" -> AppCheck.token(
                a,
                call.argument<String>("appId") ?: "",
                call.argument<String>("apiKey") ?: "",
                call.argument<String>("projectId") ?: ""
            ) { result.success(it) }
            "bioAuth" -> { bioAuth(); result.success(null) }
            "devAuth" -> devAuth(result)
            "elapsed" -> result.success(android.os.SystemClock.elapsedRealtime())
            "bootCount" -> result.success(Settings.Global.getInt(a.contentResolver, Settings.Global.BOOT_COUNT, 0))
            "exactOk" -> result.success(Store.canExact(Store.am(a)))
            "exactSettings" -> {
                try {
                    if (android.os.Build.VERSION.SDK_INT >= 31) {
                        a.startActivity(
                            android.content.Intent(
                                "android.settings.REQUEST_SCHEDULE_EXACT_ALARM",
                                android.net.Uri.parse("package:" + a.packageName)
                            )
                        )
                    }
                } catch (_e: Throwable) { Store.log(_e) }
                result.success(null)
            }
            "exitApp" -> { exitApp(); result.success(null) }
            "astGet" -> result.success(astGet())
            "astSet" -> { astSet(call.argument<String>("json")); result.success(null) }
            "astNative" -> result.success(astNative())
            "astVis" -> { astVis(call.argument<Boolean>("v") ?: false); result.success(null) }
            "astTake" -> result.success(astTake())
            "zkGet" -> result.success(ZikrVol.enabled(a))
            "zkSet" -> { ZikrVol.setEnabled(a, call.argument<Boolean>("on") ?: false); result.success(null) }
            "zkTake" -> result.success(ZikrVol.take(a))
            "gAuth" -> { gAuth(call.argument<Boolean>("interactive") ?: false); result.success(null) }
            "gPick" -> { gPick(); result.success(null) }
            "gForget" -> { GAuth.forget(a); result.success(null) }
            "gSetAcc" -> { GAuth.setAcc(a, call.argument<String>("email")); result.success(null) }
            "setSecure" -> {
                val on = call.argument<Boolean>("on") ?: false
                a.runOnUiThread {
                    if (on) a.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    else a.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    fun permState(): String {
        val o = JSONObject()
        try {
            var notif = Notif.canShow(a, null)
            if (Build.VERSION.SDK_INT >= 33 &&
                a.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
            ) {
                notif = false
            }
            val overlay = Build.VERSION.SDK_INT < 23 || Settings.canDrawOverlays(a)
            val battery = if (Build.VERSION.SDK_INT >= 23) {
                (a.getSystemService(Context.POWER_SERVICE) as PowerManager).isIgnoringBatteryOptimizations(a.packageName)
            } else true
            o.put("notif", notif).put("overlay", overlay).put("battery", battery)
            o.put("a11y", a11yOn())
            if (oemAuto()) o.put("auto", Store.p(a).getBoolean("auto_done", false))
            
        } catch (_e: Exception) { Store.log(_e) }
        return o.toString()
    }

    private fun oemAuto(): Boolean {
        val m = ("${Build.MANUFACTURER} ${Build.BRAND}").lowercase(Locale.ROOT)
        val k = arrayOf(
            "xiaomi", "redmi", "poco", "oppo", "realme", "oneplus", "vivo", "iqoo",
            "huawei", "honor", "samsung", "tecno", "infinix", "itel", "transsion", "meizu", "asus"
        )
        return k.any { m.contains(it) }
    }

    private fun openAutoStart(): Boolean {
        val t = arrayOf(
            arrayOf("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"),
            arrayOf("com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"),
            arrayOf("com.coloros.safecenter", "com.coloros.safecenter.startupapp.StartupAppListActivity"),
            arrayOf("com.oppo.safe", "com.oppo.safe.permission.startup.StartupAppListActivity"),
            arrayOf("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"),
            arrayOf("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity"),
            arrayOf("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.BgStartUpManager"),
            arrayOf("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
            arrayOf("com.huawei.systemmanager", "com.huawei.systemmanager.optimize.process.ProtectActivity"),
            arrayOf("com.samsung.android.lool", "com.samsung.android.sm.battery.ui.BatteryActivity"),
            arrayOf("com.samsung.android.lool", "com.samsung.android.sm.ui.battery.BatteryActivity"),
            arrayOf("com.oneplus.security", "com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity"),
            arrayOf("com.transsion.phonemaster", "com.cyin.himgr.autostart.AutoStartActivity"),
            arrayOf("com.asus.mobilemanager", "com.asus.mobilemanager.autostart.AutoStartActivity"),
            arrayOf("com.meizu.safe", "com.meizu.safe.security.SHOW_APPSEC")
        )
        for (x in t) {
            try {
                val i = Intent().setComponent(ComponentName(x[0], x[1])).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                a.startActivity(i)
                return true
            } catch (_e: Exception) { Store.log(_e) }
        }
        return false
    }

    fun perm(which: String?) {
        a.runOnUiThread {
            try {
                                val pkg = "package:${a.packageName}"
                var i: Intent? = null
                when (which) {
                    "notif" -> {
                        var settings = true
                        if (Build.VERSION.SDK_INT >= 33) {
                            val granted = a.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
                            val asked = Store.p(a).getBoolean("notif_asked", false)
                            if (!granted && (!asked || a.shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS))) {
                                Store.p(a).edit().putBoolean("notif_asked", true).apply()
                                a.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 77)
                                settings = false
                            }
                        }
                        if (settings) {
                            i = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, a.packageName)
                        } else return@runOnUiThread
                    }
                    "overlay" -> i = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse(pkg))
                    "a11y" -> openA11y()
                    "auto" -> {
                        Store.p(a).edit().putBoolean("auto_done", true).apply()
                        if (!openAutoStart()) i = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse(pkg))
                    }
                    "battery" -> i = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                }
                if (i != null) a.startActivity(i)
            } catch (_: Exception) {
                try {
                    a.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${a.packageName}")))
                } catch (_e: Exception) { Store.log(_e) }
            }
        }
    }

    fun liveSync(json: String?): String = Live.save(a, json)
    fun setKeep(on: Boolean) = KeepService.setEnabled(a, on)
    fun getKeep(): Boolean = KeepService.enabled(a)
    fun setLockScr(on: Boolean) = LockService.setEnabled(a, on)
    fun openSite(url: String?) { a.runOnUiThread { Site.open(a, url) } }
    fun getLockScr(): Boolean = LockService.enabled(a)
    fun lockScrTest() = LockService.preview(a)
    fun notifSync(json: String): Boolean = Store.saveNotifs(a, json)

    fun tlSync(json: String?) {
        TimelineWidget.save(a, json)
        TimelineWidget.schedule(a)
    }

    fun tlQueue(): String = TimelineWidget.drainQueue(a)

    fun notifTest(): Boolean {
        Notif.channels(a)
        if (!Notif.canShow(a, "dates")) return false
        val whenMs = System.currentTimeMillis() + 5000
        val `in` = Intent(a, NotifReceiver::class.java).apply {
            putExtra("id", 9001)
            putExtra("ch", "dates")
            putExtra("title", "Sinov bildirishnomasi")
            putExtra("body", "Bildirishnomalar ishlayapti.")
            putExtra("ts", whenMs)
        }
        val pi = PendingIntent.getBroadcast(a, 9001, `in`, Store.flags())
        val am = Store.am(a)
        Store.setAt(am, whenMs, pi)
        return true
    }

    fun lockScreen(): Int = AssistService.lock()

    @Suppress("DEPRECATION")
    fun openSysLauncher(): Int {
        return try {
            val pm = a.packageManager
            val h = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
            val l = pm.queryIntentActivities(h, 0)
            var best: android.content.pm.ResolveInfo? = null
            var bestSys = false
            for (r in l) {
                if (r.activityInfo == null || a.packageName == r.activityInfo.packageName) continue
                val sys = (r.activityInfo.applicationInfo.flags and ApplicationInfo.FLAG_SYSTEM) != 0
                if (best == null || (sys && !bestSys)) {
                    best = r
                    bestSys = sys
                }
            }
            if (best == null) return 0
            val i = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
                .setComponent(ComponentName(best.activityInfo.packageName, best.activityInfo.name))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED)
            a.startActivity(i)
            1
        } catch (_: Throwable) {
            0
        }
    }

    fun recents(): Int = AssistService.recents()
    fun a11yOn(): Boolean = try { AssistService.enabled(a) } catch (_: Exception) { false }

    // --- PIN uchun Android Keystore (kalit qurilmadan chiqmaydi, zaxiraga tushmaydi) ---
    private val ksAlias = "madeena_pin_hmac_v1"

    private fun ksOpen(): java.security.KeyStore =
        java.security.KeyStore.getInstance("AndroidKeyStore").apply { load(null) }

    /** true/false = aniq javob; null = Keystore xatosi (bunda PIN o'chirilmaydi). */
    fun ksHas(): Boolean? = try { ksOpen().containsAlias(ksAlias) } catch (_: Exception) { null }

    /** base64 ma'lumotni HMAC-SHA256 qiladi (kalit yo'q bo'lsa yaratadi). Xato bo'lsa null. */
    fun ksSign(b64: String?): String? {
        if (b64.isNullOrEmpty()) return null
        return try {
            val ks = ksOpen()
            val key: javax.crypto.SecretKey = (ks.getKey(ksAlias, null) as? javax.crypto.SecretKey) ?: run {
                val kg = javax.crypto.KeyGenerator.getInstance(
                    android.security.keystore.KeyProperties.KEY_ALGORITHM_HMAC_SHA256, "AndroidKeyStore"
                )
                kg.init(
                    android.security.keystore.KeyGenParameterSpec.Builder(
                        ksAlias, android.security.keystore.KeyProperties.PURPOSE_SIGN
                    ).build()
                )
                kg.generateKey()
            }
            val mac = javax.crypto.Mac.getInstance("HmacSHA256")
            mac.init(key)
            val out = mac.doFinal(android.util.Base64.decode(b64, android.util.Base64.NO_WRAP))
            android.util.Base64.encodeToString(out, android.util.Base64.NO_WRAP)
        } catch (_: Exception) {
            null
        }
    }

    private var devPending: MethodChannel.Result? = null

    /** Telefon qulfini (PIN, naqsh, parol) so'raydi: "ok", "fail" yoki "no_lock". */
    private fun devAuth(result: MethodChannel.Result) {
        if (devPending != null) {
            result.success("fail")
            return
        }
        try {
            val km = a.getSystemService(android.content.Context.KEYGUARD_SERVICE) as android.app.KeyguardManager
            @Suppress("DEPRECATION")
            val i = km.createConfirmDeviceCredentialIntent("Madeena", "Yangi PIN uchun telefon qulfini tasdiqlang")
            if (i == null) {
                result.success("no_lock")
                return
            }
            devPending = result
            a.startActivityForResult(i, REQ_DEVICE_AUTH)
        } catch (_e: Throwable) {
            Store.log(_e)
            devPending = null
            result.success("fail")
        }
    }

    fun onDevAuthResult(ok: Boolean) {
        devPending?.success(if (ok) "ok" else "fail")
        devPending = null
    }

    fun bioAvail(): Boolean {
        return try {
            val bioAuthFlags = BiometricManager.Authenticators.BIOMETRIC_STRONG or BiometricManager.Authenticators.BIOMETRIC_WEAK
            BiometricManager.from(a).canAuthenticate(bioAuthFlags) == BiometricManager.BIOMETRIC_SUCCESS
        } catch (_: Throwable) {
            false
        }
    }

    fun bioAuth() {
        a.runOnUiThread {
            try {
                val bioAuthFlags = BiometricManager.Authenticators.BIOMETRIC_STRONG or BiometricManager.Authenticators.BIOMETRIC_WEAK
                val info = BiometricPrompt.PromptInfo.Builder()
                    .setTitle("Madeena")
                    .setSubtitle("Barmoq izi bilan oching")
                    .setAllowedAuthenticators(bioAuthFlags)
                    .setNegativeButtonText("PIN")
                    .build()
                BiometricPrompt(
                    a as FragmentActivity,
                    ContextCompat.getMainExecutor(a),
                    object : BiometricPrompt.AuthenticationCallback() {
                        override fun onAuthenticationSucceeded(r: BiometricPrompt.AuthenticationResult) {
                            (a as? MainActivity)?.emitEvent("lkBio", mapOf("ok" to true, "reason" to ""))
                        }

                        override fun onAuthenticationError(code: Int, msg: CharSequence) {
                            (a as? MainActivity)?.emitEvent("lkBio", mapOf("ok" to false, "reason" to "pin"))
                        }
                    }
                ).authenticate(info)
            } catch (_: Throwable) {
                (a as? MainActivity)?.emitEvent("lkBio", mapOf("ok" to false, "reason" to "pin"))
            }
        }
    }

    fun exitApp() {
        a.runOnUiThread { a.finish() }
    }

    fun astGet(): String = FloatBtn.get(a)
    fun astSet(json: String?) = FloatBtn.set(a, json)
    fun astNative(): Boolean = FloatBtn.active()
    fun astVis(v: Boolean) = FloatBtn.jsVis(v)
    fun astTake(): String = FloatBtn.take()
    fun gAuth(interactive: Boolean) { a.runOnUiThread { GAuth.authorize(a, interactive) } }
    fun gPick() { a.runOnUiThread { GAuth.pick(a) } }
}
