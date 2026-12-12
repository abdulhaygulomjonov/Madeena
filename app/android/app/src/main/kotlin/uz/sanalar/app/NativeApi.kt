package uz.sanalar.app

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

class NativeApi(private val a: Activity) : MethodChannel.MethodCallHandler {
    private val icCache = HashMap<String, String>()

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "permState" -> result.success(permState())
            "perm" -> { perm(call.argument<String>("which")); result.success(null) }
            "liveSync" -> result.success(liveSync(call.argument<String>("json")))
            "setKeep" -> { setKeep(call.argument<Boolean>("on") ?: false); result.success(null) }
            "getKeep" -> result.success(getKeep())
            "setLockScr" -> { setLockScr(call.argument<Boolean>("on") ?: false); result.success(null) }
            "openSite" -> { openSite(call.argument<String>("url")); result.success(null) }
            "getLockScr" -> result.success(getLockScr())
            "lockScrTest" -> { lockScrTest(); result.success(null) }
            "notifSync" -> { notifSync(call.argument<String>("json") ?: "[]"); result.success(null) }
            "tlSync" -> { tlSync(call.argument<String>("json")); result.success(null) }
            "tlQueue" -> result.success(tlQueue())
            "notifTest" -> result.success(notifTest())
            "notifSettings" -> { notifSettings(); result.success(null) }
            "appList" -> result.success(appList())
            "appIcon" -> result.success(appIcon(call.argument<String>("pkg")))
            "openA11y" -> { openA11y(); result.success(null) }
            "winBg" -> { winBg(call.argument<String>("css") ?: ""); result.success(null) }
            "bar" -> {
                bar(
                    call.argument<String>("top") ?: "#F5EADB",
                    call.argument<Boolean>("topLight") ?: true,
                    call.argument<String>("bot") ?: "#F5EADB",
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
            "bioAuth" -> { bioAuth(); result.success(null) }
            "exitApp" -> { exitApp(); result.success(null) }
            "recentPerm" -> result.success(recentPerm(call.argument<Boolean>("ask") ?: false))
            "recentFiles" -> result.success(recentFiles(call.argument<Int>("n") ?: 20))
            "readMedia" -> result.success(readMedia(call.argument<String>("id") ?: "0", call.argument<Int>("idx") ?: 0))
            "astGet" -> result.success(astGet())
            "astSet" -> { astSet(call.argument<String>("json")); result.success(null) }
            "astNative" -> result.success(astNative())
            "astVis" -> { astVis(call.argument<Boolean>("v") ?: false); result.success(null) }
            "astTake" -> result.success(astTake())
            "gAuth" -> { gAuth(call.argument<Boolean>("interactive") ?: false); result.success(null) }
            "gPick" -> { gPick(); result.success(null) }
            "gSetAcc" -> { GAuth.setAcc(a, call.argument<String>("email")); result.success(null) }
            "bgSave" -> result.success(
                try {
                    SyncWorker.save(
                        a,
                        call.argument<String>("pack") ?: "",
                        call.argument<String>("email") ?: "",
                        call.argument<Number>("su")?.toLong() ?: 0L,
                        call.argument<Number>("u")?.toLong() ?: 0L,
                        call.argument<String>("mine") ?: ""
                    )
                    true
                } catch (_: Exception) {
                    false
                }
            )
            "bgCancel" -> {
                try {
                    SyncWorker.cancel(a)
                } catch (_e: Exception) { Store.log(_e) }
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
            o.put("a11y", a11yOn()).put("media", mediaOk())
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
                if (a.packageManager.resolveActivity(i, 0) == null) continue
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
                    "media" -> {
                        val asked = Store.p(a).getBoolean("media_asked", false)
                        Store.p(a).edit().putBoolean("media_asked", true).apply()
                        if (!asked) recentPerm(true)
                        else i = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse(pkg))
                    }
                    "auto" -> {
                        Store.p(a).edit().putBoolean("auto_done", true).apply()
                        if (!openAutoStart()) i = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse(pkg))
                    }
                    "battery" -> i = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse(pkg))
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
    fun notifSync(json: String) = Store.saveNotifs(a, json)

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

    fun notifSettings() {
        a.runOnUiThread {
            try {
                a.startActivity(
                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, a.packageName)
                )
            } catch (_e: Exception) { Store.log(_e) }
        }
    }

    fun appList(): String {
        val arr = JSONArray()
        try {
            val pm = a.packageManager
            val q = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
            val seen = HashSet<String>()
            val list = ArrayList<Array<String>>()
            for (r in pm.queryIntentActivities(q, 0)) {
                val p = r.activityInfo.packageName
                if (p == a.packageName || !seen.add(p)) continue
                list.add(arrayOf(r.loadLabel(pm).toString(), p))
            }
            list.sortWith { x, y -> x[0].compareTo(y[0], ignoreCase = true) }
            for (x in list) arr.put(JSONObject().put("n", x[0]).put("p", x[1]))
        } catch (_e: Exception) { Store.log(_e) }
        return arr.toString()
    }

    fun appIcon(pkg: String?): String {
        return try {
            if (pkg.isNullOrEmpty()) return ""
            synchronized(icCache) {
                icCache[pkg]?.let { return it }
            }
            val pm = a.packageManager
            var d: Drawable? = null
            try {
                pm.getLaunchIntentForPackage(pkg)?.let { d = pm.getActivityIcon(it) }
            } catch (_e: Throwable) { Store.log(_e) }
            if (d == null) d = pm.getApplicationIcon(pkg)
            val sz = 120
            val bm = Bitmap.createBitmap(sz, sz, Bitmap.Config.ARGB_8888)
            val cv = Canvas(bm)
            d!!.setBounds(0, 0, sz, sz)
            d!!.draw(cv)
            val bo = ByteArrayOutputStream()
            bm.compress(Bitmap.CompressFormat.PNG, 100, bo)
            bm.recycle()
            val r = "data:image/png;base64," + Base64.encodeToString(bo.toByteArray(), Base64.NO_WRAP)
            synchronized(icCache) { icCache[pkg] = r }
            r
        } catch (_: Throwable) {
            ""
        }
    }

    fun openA11y() {
        try {
            a.startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (_e: Exception) { Store.log(_e) }
    }

    fun winBg(css: String) {
        try {
            val p = css.replace(Regex("[^0-9.,]"), "").split(",")
            val col = Color.rgb(p[0].toFloat().toInt(), p[1].toFloat().toInt(), p[2].toFloat().toInt())
            a.runOnUiThread {
                try {
                    a.window.setBackgroundDrawable(ColorDrawable(col))
                    a.window.decorView.setBackgroundColor(col)
                } catch (_e: Throwable) { Store.log(_e) }
            }
        } catch (_e: Throwable) { Store.log(_e) }
    }

    @Suppress("DEPRECATION")
    fun bar(top: String, topLight: Boolean, bot: String, botLight: Boolean) {
        a.runOnUiThread {
            try {
                val w = a.window
                w.clearFlags(WindowManager.LayoutParams.FLAG_TRANSLUCENT_STATUS or WindowManager.LayoutParams.FLAG_TRANSLUCENT_NAVIGATION)
                w.addFlags(WindowManager.LayoutParams.FLAG_DRAWS_SYSTEM_BAR_BACKGROUNDS)
                w.statusBarColor = Color.parseColor(top)
                w.navigationBarColor = Color.parseColor(bot)
                var v = w.decorView.systemUiVisibility
                if (Build.VERSION.SDK_INT >= 23) {
                    v = if (topLight) v or View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR
                    else v and View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR.inv()
                }
                if (Build.VERSION.SDK_INT >= 26) {
                    v = if (botLight) v or View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR
                    else v and View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR.inv()
                }
                w.decorView.systemUiVisibility = v
            } catch (_e: Exception) { Store.log(_e) }
        }
    }

    fun isHome(): Boolean = MainActivity.HOME

    fun homeDefault(): Boolean {
        return try {
            val h = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
            val r = a.packageManager.resolveActivity(h, PackageManager.MATCH_DEFAULT_ONLY)
            r?.activityInfo != null && a.packageName == r.activityInfo.packageName
        } catch (_: Exception) {
            false
        }
    }

    fun unlockNow() {
        afterUnlock {
            try {
                (a as? MainActivity)?.lkUnlocked()
            } catch (_e: Throwable) { Store.log(_e) }
        }
    }

    @Suppress("DEPRECATION")
    private fun afterUnlock(go: Runnable) {
        a.runOnUiThread {
            try {
                val km = a.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
                if (km != null && km.isKeyguardLocked && Build.VERSION.SDK_INT >= 26) {
                    km.requestDismissKeyguard(a, object : KeyguardManager.KeyguardDismissCallback() {
                        override fun onDismissSucceeded() {
                            try { go.run() } catch (_e: Throwable) { Store.log(_e) }
                        }
                    })
                    return@runOnUiThread
                }
            } catch (_e: Throwable) { Store.log(_e) }
            try { go.run() } catch (_e: Throwable) { Store.log(_e) }
        }
    }

    fun launchApp(pkg: String): Boolean {
        return try {
            val i = a.packageManager.getLaunchIntentForPackage(pkg) ?: return false
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            afterUnlock { a.startActivity(i) }
            true
        } catch (_: Exception) {
            false
        }
    }

    fun appInfo(pkg: String) {
        try {
            a.startActivity(
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$pkg"))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        } catch (_e: Exception) { Store.log(_e) }
    }

    fun setWall(dataUrl: String?): Boolean {
        return try {
            if (dataUrl == null) return false
            val c = dataUrl.indexOf(',')
            val raw = Base64.decode(dataUrl.substring(c + 1), Base64.DEFAULT)
            val bm = BitmapFactory.decodeByteArray(raw, 0, raw.size) ?: return false
            Thread {
                try {
                    val wm = WallpaperManager.getInstance(a)
                    if (Build.VERSION.SDK_INT >= 24) {
                        wm.setBitmap(bm, null, true, WallpaperManager.FLAG_SYSTEM or WallpaperManager.FLAG_LOCK)
                    } else {
                        wm.setBitmap(bm)
                    }
                } catch (_e: Throwable) { Store.log(_e) }
            }.start()
            true
        } catch (_: Throwable) {
            false
        }
    }

    fun homeSet() {
        try {
            a.startActivity(Intent(Settings.ACTION_HOME_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (_: Exception) {
            try {
                a.startActivity(Intent(Settings.ACTION_MANAGE_DEFAULT_APPS_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            } catch (_e: Exception) { Store.log(_e) }
        }
    }

    fun shortcuts(pkg: String): String {
        try {
            if (Build.VERSION.SDK_INT >= 25) return shortcutsImpl(pkg)
        } catch (_e: Exception) { Store.log(_e) }
        return "[]"
    }

    @TargetApi(25)
    private fun shortcutsImpl(pkg: String): String {
        val arr = JSONArray()
        val la = a.getSystemService(Context.LAUNCHER_APPS_SERVICE) as? LauncherApps ?: return arr.toString()
        if (!la.hasShortcutHostPermission()) return arr.toString()
        val q = LauncherApps.ShortcutQuery().apply {
            setPackage(pkg)
            setQueryFlags(
                LauncherApps.ShortcutQuery.FLAG_MATCH_DYNAMIC
                    or LauncherApps.ShortcutQuery.FLAG_MATCH_MANIFEST
                    or LauncherApps.ShortcutQuery.FLAG_MATCH_PINNED
            )
        }
        val l = la.getShortcuts(q, Process.myUserHandle()) ?: return arr.toString()
        for (si in l) {
            if (arr.length() >= 10) break
            if (!si.isEnabled) continue
            val n = si.shortLabel ?: si.longLabel ?: continue
            arr.put(JSONObject().put("id", si.id).put("n", n.toString()))
        }
        return arr.toString()
    }

    fun startShortcut(pkg: String, id: String): Boolean {
        try {
            if (Build.VERSION.SDK_INT >= 25) return startShortcutImpl(pkg, id)
        } catch (_e: Exception) { Store.log(_e) }
        return false
    }

    @TargetApi(25)
    private fun startShortcutImpl(pkg: String, id: String): Boolean {
        val la = a.getSystemService(Context.LAUNCHER_APPS_SERVICE) as? LauncherApps ?: return false
        la.startShortcut(pkg, id, null, null, Process.myUserHandle())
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

    private fun mediaOk(): Boolean {
        try {
            if (Build.VERSION.SDK_INT >= 33) {
                return a.checkSelfPermission("android.permission.READ_MEDIA_IMAGES") == PackageManager.PERMISSION_GRANTED ||
                    a.checkSelfPermission("android.permission.READ_MEDIA_VIDEO") == PackageManager.PERMISSION_GRANTED
            }
            if (Build.VERSION.SDK_INT >= 23) {
                return a.checkSelfPermission("android.permission.READ_EXTERNAL_STORAGE") == PackageManager.PERMISSION_GRANTED
            }
        } catch (_e: Exception) { Store.log(_e) }
        return true
    }

    fun recentPerm(ask: Boolean): Boolean {
        val ok = mediaOk()
        if (!ok && ask) {
            val p = if (Build.VERSION.SDK_INT >= 33) {
                arrayOf("android.permission.READ_MEDIA_IMAGES", "android.permission.READ_MEDIA_VIDEO")
            } else {
                arrayOf("android.permission.READ_EXTERNAL_STORAGE")
            }
            a.runOnUiThread {
                try { a.requestPermissions(p, 7711) } catch (_e: Exception) { Store.log(_e) }
            }
        }
        return ok
    }

    @Suppress("DEPRECATION")
    fun recentFiles(n: Int): String {
        val sb = StringBuilder("[")
        try {
            if (!mediaOk()) return "[]"
            val base = MediaStore.Files.getContentUri("external")
            val sel = "${MediaStore.Files.FileColumns.SIZE}>0 AND ${MediaStore.Files.FileColumns.MEDIA_TYPE} IN (1,2,3${if (Build.VERSION.SDK_INT < 33) ",0" else ""})"
            a.contentResolver.query(
                base,
                arrayOf(
                    MediaStore.MediaColumns._ID,
                    MediaStore.MediaColumns.DISPLAY_NAME,
                    MediaStore.MediaColumns.SIZE,
                    MediaStore.MediaColumns.MIME_TYPE,
                    MediaStore.MediaColumns.DATE_ADDED
                ),
                sel,
                null,
                "${MediaStore.MediaColumns.DATE_ADDED} DESC"
            )?.use { c ->
                var k = 0
                while (c.moveToNext() && k < n) {
                    val nm = c.getString(1) ?: continue
                    if (k > 0) sb.append(",")
                    sb.append("{\"id\":").append(c.getLong(0))
                        .append(",\"name\":").append(JSONObject.quote(nm))
                        .append(",\"size\":").append(c.getLong(2))
                        .append(",\"type\":").append(JSONObject.quote(c.getString(3) ?: ""))
                        .append(",\"t\":").append(c.getLong(4)).append("}")
                    k++
                }
            }
        } catch (_e: Exception) { Store.log(_e) }
        return sb.append("]").toString()
    }

    fun readMedia(id: String, idx: Int): String {
        var pfd: ParcelFileDescriptor? = null
        return try {
            val u = ContentUris.withAppendedId(MediaStore.Files.getContentUri("external"), id.toLong())
            pfd = a.contentResolver.openFileDescriptor(u, "r") ?: return ""
            val input = FileInputStream(pfd.fileDescriptor)
            val ch = input.channel
            val off = idx.toLong() * 786432L
            if (off >= ch.size()) return ""
            ch.position(off)
            val b = ByteArray(786432)
            var n = 0
            while (n < b.size) {
                val r = input.read(b, n, b.size - n)
                if (r <= 0) break
                n += r
            }
            Base64.encodeToString(b, 0, n, Base64.NO_WRAP)
        } catch (_: Exception) {
            ""
        } finally {
            try { pfd?.close() } catch (_e: Exception) { Store.log(_e) }
        }
    }

    fun astGet(): String = FloatBtn.get(a)
    fun astSet(json: String?) = FloatBtn.set(a, json)
    fun astNative(): Boolean = FloatBtn.active()
    fun astVis(v: Boolean) = FloatBtn.jsVis(v)
    fun astTake(): String = FloatBtn.take()
    fun gAuth(interactive: Boolean) { a.runOnUiThread { GAuth.authorize(a, interactive) } }
    fun gPick() { a.runOnUiThread { GAuth.pick(a) } }
}
