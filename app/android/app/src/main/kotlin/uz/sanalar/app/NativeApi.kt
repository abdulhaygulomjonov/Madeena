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
            "soundCfg" -> { soundCfg(call.argument<String>("json")); result.success(null) }
            "soundInfo" -> result.success(soundInfo())
            "soundPick" -> { soundPick(); result.success(null) }
            "soundClear" -> { soundClear(); result.success(null) }
            "soundPreview" -> { soundPreview(); result.success(null) }
            "blkApps" -> result.success(blkApps())
            "appIcon" -> result.success(appIcon(call.argument<String>("pkg")))
            "blkState" -> result.success(blkState())
            "blkTexts" -> { blkTexts(call.argument<String>("json") ?: "{}"); result.success(null) }
            "blkRelease" -> result.success(blkRelease())
            "relLockStart" -> { relLockStart(); result.success(null) }
            "relLockLeft" -> result.success(relLockLeft())
            "blkOpenA11y" -> { blkOpenA11y(); result.success(null) }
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
            "alGet" -> result.success(alGet())
            "alEnable" -> result.success(alEnable(call.argument<String>("pw"), call.argument<String>("waitMs") ?: "0"))
            "alRequestOff" -> result.success(alRequestOff(call.argument<String>("pw")))
            "alCancelOff" -> { alCancelOff(); result.success(null) }
            "alOff" -> result.success(alOff(call.argument<String>("pw")))
            "alWords" -> result.success(alWords(call.argument<String>("json") ?: "[]"))
            "sxCfgGet" -> result.success(sxCfgGet())
            "sxCfgSet" -> { sxCfgSet(call.argument<String>("json") ?: "{}"); result.success(null) }
            "sxState" -> result.success(sxState())
            "sxAsk" -> result.success(sxAsk(call.argument<String>("pkg") ?: ""))
            "sxBlock" -> { sxBlock(call.argument<String>("pkgs") ?: "[]", call.argument<Double>("ms") ?: 0.0); result.success(null) }
            "sxUnblock" -> result.success(sxUnblock(call.argument<String>("pkg") ?: ""))
            "sxBlocks" -> result.success(sxBlocks())
            "schedGet" -> result.success(schedGet())
            "schedSave" -> result.success(schedSave(call.argument<String>("json") ?: "[]"))
            "nfLog" -> result.success(nfLog())
            "nfClear" -> { nfClear(); result.success(null) }
            "nfOpenSettings" -> { nfOpenSettings(); result.success(null) }
            "bioAvail" -> result.success(bioAvail())
            "bioAuth" -> { bioAuth(); result.success(null) }
            "exitApp" -> { exitApp(); result.success(null) }
            "recentPerm" -> result.success(recentPerm(call.argument<Boolean>("ask") ?: false))
            "recentFiles" -> result.success(recentFiles(call.argument<Int>("n") ?: 20))
            "readMedia" -> result.success(readMedia(call.argument<String>("id") ?: "0", call.argument<Int>("idx") ?: 0))
            "vaultPut" -> result.success(
                vaultPut(
                    call.argument<String>("id") ?: "",
                    call.argument<String>("meta") ?: "{}",
                    call.argument<Int>("idx") ?: 0,
                    call.argument<String>("b64") ?: "",
                    call.argument<Boolean>("last") ?: false
                )
            )
            "vaultList" -> result.success(vaultList())
            "vaultMeta" -> result.success(vaultMeta(call.argument<String>("id") ?: ""))
            "vaultRead" -> result.success(vaultRead(call.argument<String>("id") ?: "", call.argument<Int>("idx") ?: 0))
            "vaultDel" -> result.success(vaultDel(call.argument<String>("id") ?: ""))
            "saveState" -> result.success(saveState(call.argument<String>("json")))
            "loadState" -> result.success(loadState())
            "saveDocBackup" -> result.success(saveDocBackup(call.argument<String>("json")))
            "saveVaultFile" -> result.success(
                saveVaultFile(
                    call.argument<String>("name"),
                    call.argument<String>("mime"),
                    call.argument<String>("base64")
                )
            )
            "astGet" -> result.success(astGet())
            "astSet" -> { astSet(call.argument<String>("json")); result.success(null) }
            "astNative" -> result.success(astNative())
            "astVis" -> { astVis(call.argument<Boolean>("v") ?: false); result.success(null) }
            "astTake" -> result.success(astTake())
            "gAuth" -> { gAuth(call.argument<Boolean>("interactive") ?: false); result.success(null) }
            "gPick" -> { gPick(); result.success(null) }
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
            val exact = if (Build.VERSION.SDK_INT >= 31) Store.am(a).canScheduleExactAlarms() else true
            val fsi = if (Build.VERSION.SDK_INT >= 34) {
                (a.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).canUseFullScreenIntent()
            } else true
            val battery = if (Build.VERSION.SDK_INT >= 23) {
                (a.getSystemService(Context.POWER_SERVICE) as PowerManager).isIgnoringBatteryOptimizations(a.packageName)
            } else true
            o.put("notif", notif).put("overlay", overlay).put("exact", exact).put("fsi", fsi).put("battery", battery)
            if (oemAuto()) o.put("auto", Store.p(a).getBoolean("auto_done", false))
            o.put("vpn", true).put("svc", true)
        } catch (_: Exception) {
        }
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
            } catch (_: Exception) {
            }
        }
        return false
    }

    fun perm(which: String?) {
        a.runOnUiThread {
            try {
                PermGate.open(a, which)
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
                    "exact" -> i = Intent("android.settings.REQUEST_SCHEDULE_EXACT_ALARM", Uri.parse(pkg))
                    "fsi" -> i = Intent("android.settings.MANAGE_APP_USE_FULL_SCREEN_INTENT", Uri.parse(pkg))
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
                } catch (_: Exception) {
                }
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
        Store.setExact(am, whenMs, pi, Store.canExact(am))
        return true
    }

    fun notifSettings() {
        a.runOnUiThread {
            try {
                a.startActivity(
                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, a.packageName)
                )
            } catch (_: Exception) {
            }
        }
    }

    fun soundCfg(json: String?) = Store.saveSnd(a, json)

    fun soundInfo(): String {
        val o = JSONObject()
        try {
            o.put("has", Store.sndFile(a).exists())
            o.put("name", Store.p(a).getString(Store.SNDN, ""))
        } catch (_: Exception) {
        }
        return o.toString()
    }

    fun soundPick() {
        a.runOnUiThread {
            try {
                val i = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "audio/*"
                }
                a.startActivityForResult(i, MainActivity.RQ_SOUND)
            } catch (_: Exception) {
            }
        }
    }

    fun soundClear() {
        try {
            Store.sndFile(a).delete()
            Store.p(a).edit().remove(Store.SNDN).apply()
        } catch (_: Exception) {
        }
    }

    fun soundPreview() {
        a.runOnUiThread { SndPreview.toggle(a) }
    }

    fun blkApps(): String {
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
        } catch (_: Exception) {
        }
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
            } catch (_: Throwable) {
            }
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

    fun blkState(): String {
        val o = JSONObject()
        try {
            o.put("on", Blk.on(a)).put("a11y", Blk.a11y(a))
        } catch (_: Exception) {
        }
        return o.toString()
    }

    fun blkTexts(json: String) {
        Blk.p(a).edit().putString("blk_txt", json).apply()
    }

    fun blkRelease(): String {
        return try {
            if (Blk.relLeftMs(a) > 0) return "locked"
            Blk.p(a).edit()
                .putBoolean("blk_on", false)
                .putLong("blk_req", 0)
                .remove("blk_hash")
                .remove("blk_salt")
                .remove("blk_pkgs")
                .putBoolean("al_on", false)
                .putLong("al_req", 0)
                .putString("sx_tb", "{}")
                .putString("sx_sch", "[]")
                .apply()
            try { Sess.endSession(a) } catch (_: Exception) {}
            "ok"
        } catch (_: Exception) {
            "err"
        }
    }

    fun relLockStart() {
        try { Blk.relLockStart(a) } catch (_: Exception) {}
    }

    fun relLockLeft(): Long {
        return try { Blk.relLeftMs(a) } catch (_: Exception) { 0L }
    }

    fun blkOpenA11y() {
        try {
            PermGate.open(a, "a11y")
            a.startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (_: Exception) {
        }
    }

    fun winBg(css: String) {
        try {
            val p = css.replace(Regex("[^0-9.,]"), "").split(",")
            val col = Color.rgb(p[0].toFloat().toInt(), p[1].toFloat().toInt(), p[2].toFloat().toInt())
            a.runOnUiThread {
                try {
                    a.window.setBackgroundDrawable(ColorDrawable(col))
                    a.window.decorView.setBackgroundColor(col)
                } catch (_: Throwable) {
                }
            }
        } catch (_: Throwable) {
        }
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
            } catch (_: Exception) {
            }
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
            } catch (_: Throwable) {
            }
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
                            try { go.run() } catch (_: Throwable) {}
                        }
                    })
                    return@runOnUiThread
                }
            } catch (_: Throwable) {
            }
            try { go.run() } catch (_: Throwable) {}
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
        } catch (_: Exception) {
        }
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
                } catch (_: Throwable) {
                }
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
            } catch (_: Exception) {
            }
        }
    }

    fun shortcuts(pkg: String): String {
        try {
            if (Build.VERSION.SDK_INT >= 25) return shortcutsImpl(pkg)
        } catch (_: Exception) {
        }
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
        } catch (_: Exception) {
        }
        return false
    }

    @TargetApi(25)
    private fun startShortcutImpl(pkg: String, id: String): Boolean {
        val la = a.getSystemService(Context.LAUNCHER_APPS_SERVICE) as? LauncherApps ?: return false
        la.startShortcut(pkg, id, null, null, Process.myUserHandle())
        return true
    }

    fun lockScreen(): Int = BlkService.lock()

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

    fun recents(): Int = BlkService.recents()
    fun a11yOn(): Boolean = try { Blk.a11y(a) } catch (_: Exception) { false }

    fun alGet(): String = Filtr.state(a).toString()

    fun alEnable(pw: String?, waitMs: String): String {
        val w = try { waitMs.toLong() } catch (_: Exception) { return "bad_wait" }
        return Filtr.enable(a, pw, w)
    }

    fun alRequestOff(pw: String?): String = Filtr.requestOff(a, pw)
    fun alCancelOff() = Filtr.cancelOff(a)
    fun alOff(pw: String?): String = Filtr.off(a, pw)
    fun alWords(json: String): String = Filtr.setWords(a, json)

    fun sxCfgGet(): String = Sess.p(a).getString("sx_cfg", "{}") ?: "{}"

    fun sxCfgSet(json: String) {
        try {
            JSONObject(json)
            Sess.p(a).edit().putString("sx_cfg", json).apply()
        } catch (_: Exception) {
        }
    }

    fun sxState(): String {
        val o = JSONObject()
        try {
            o.put("a11y", Blk.a11y(a))
                .put("mono", Sess.monoOk(a))
                .put("nf", NotifFilter.enabled(a))
                .put("nfCount", JSONArray(NotifFilter.get(a)).length())
        } catch (_: Exception) {
        }
        return o.toString()
    }

    fun sxAsk(pkg: String): Boolean {
        return try {
            val ai = Intent(a, AskActivity::class.java)
                .putExtra("pkg", pkg)
                .putExtra("mode", "ask")
                .putExtra("launch", true)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NO_ANIMATION)
            afterUnlock { a.startActivity(ai) }
            true
        } catch (_: Exception) {
            false
        }
    }

    fun sxBlock(pkgs: String, ms: Double) {
        try {
            val arr = JSONArray(pkgs)
            for (i in 0 until arr.length()) {
                val p = arr.getString(i)
                if (p != a.packageName) Sess.blockFor(a, p, ms.toLong())
            }
        } catch (_: Exception) {
        }
    }

    fun sxUnblock(pkg: String): Boolean = Sess.unblock(a, pkg)
    fun sxBlocks(): String = Sess.tbActive(a)

    fun schedGet(): String {
        val o = JSONObject()
        try {
            val arr = Sess.sch(a)
            val out = JSONArray()
            for (i in 0 until arr.length()) {
                val s = arr.getJSONObject(i)
                val c = JSONObject(s.toString())
                c.put("act", Sess.schedActiveNow(s))
                out.put(c)
            }
            o.put("list", out)
        } catch (_: Exception) {
        }
        return o.toString()
    }

    fun schedSave(json: String): String = Sess.schedSave(a, json)
    fun nfLog(): String = NotifFilter.get(a)
    fun nfClear() = NotifFilter.clear(a)

    fun nfOpenSettings() {
        try {
            a.startActivity(Intent("android.settings.ACTION_NOTIFICATION_LISTENER_SETTINGS").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (_: Exception) {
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
                    .setTitle("Muslim lifestyle")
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
        } catch (_: Exception) {
        }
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
                try { a.requestPermissions(p, 7711) } catch (_: Exception) {}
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
                    if (nm.startsWith("madeena-backup")) continue
                    if (k > 0) sb.append(",")
                    sb.append("{\"id\":").append(c.getLong(0))
                        .append(",\"name\":").append(JSONObject.quote(nm))
                        .append(",\"size\":").append(c.getLong(2))
                        .append(",\"type\":").append(JSONObject.quote(c.getString(3) ?: ""))
                        .append(",\"t\":").append(c.getLong(4)).append("}")
                    k++
                }
            }
        } catch (_: Exception) {
        }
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
            try { pfd?.close() } catch (_: Exception) {}
        }
    }

    private fun vdir(): File {
        val d = File(a.noBackupFilesDir, "vault")
        if (!d.exists()) d.mkdirs()
        return d
    }

    fun vaultPut(id: String, meta: String, idx: Int, b64: String, last: Boolean): Boolean {
        return try {
            if (!id.matches(Regex("[0-9]+"))) return false
            val bin = File(vdir(), "$id.bin")
            if (idx == 0) File(vdir(), "$id.meta").delete()
            val d = Base64.decode(b64, Base64.DEFAULT)
            FileOutputStream(bin, idx > 0).use {
                it.write(d)
                it.flush()
            }
            if (last) {
                val tmp = File(vdir(), "$id.meta.tmp")
                FileOutputStream(tmp).use {
                    it.write(meta.toByteArray(Charsets.UTF_8))
                    it.flush()
                }
                return tmp.renameTo(File(vdir(), "$id.meta"))
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    fun vaultList(): String {
        val sb = StringBuilder("[")
        try {
            vdir().listFiles()?.forEach { f ->
                val n = f.name
                if (n.endsWith(".meta")) {
                    if (sb.length > 1) sb.append(",")
                    sb.append("{\"id\":").append(n.substring(0, n.length - 5)).append("}")
                }
            }
        } catch (_: Exception) {
        }
        return sb.append("]").toString()
    }

    fun vaultMeta(id: String): String {
        return try {
            rs(FileInputStream(File(vdir(), id.replace(Regex("[^0-9]"), "") + ".meta")))
        } catch (_: Exception) {
            ""
        }
    }

    fun vaultRead(id: String, idx: Int): String {
        return try {
            val f = File(vdir(), id.replace(Regex("[^0-9]"), "") + ".bin")
            RandomAccessFile(f, "r").use { r ->
                val off = idx.toLong() * 786432L
                if (off >= r.length()) return ""
                val n = minOf(786432L, r.length() - off).toInt()
                val b = ByteArray(n)
                r.seek(off)
                r.readFully(b)
                Base64.encodeToString(b, Base64.NO_WRAP)
            }
        } catch (_: Exception) {
            ""
        }
    }

    fun vaultDel(id: String): Boolean {
        return try {
            val k = id.replace(Regex("[^0-9]"), "")
            File(vdir(), "$k.meta").delete()
            File(vdir(), "$k.bin").delete()
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun rs(i: InputStream): String {
        return try {
            val b = ByteArrayOutputStream()
            val t = ByteArray(8192)
            var n: Int
            while (i.read(t).also { n = it } > 0) b.write(t, 0, n)
            i.close()
            b.toString("UTF-8")
        } catch (_: Exception) {
            ""
        }
    }

    private fun docUri(): Uri? {
        try {
            if (Build.VERSION.SDK_INT < 29) return null
            val base = MediaStore.Files.getContentUri("external")
            a.contentResolver.query(
                base,
                arrayOf(MediaStore.MediaColumns._ID),
                "${MediaStore.MediaColumns.DISPLAY_NAME}=? AND ${MediaStore.MediaColumns.RELATIVE_PATH} LIKE ?",
                arrayOf("madeena-backup.json", "Documents/Madeena%"),
                null
            )?.use { c ->
                if (c.moveToFirst()) return ContentUris.withAppendedId(base, c.getLong(0))
            }
        } catch (_: Exception) {
        }
        return null
    }

    fun saveState(json: String?): Boolean {
        if (json == null || json.length < 2) return false
        return try {
            val dir = a.filesDir
            val f = File(dir, "madeena-state.json")
            val tmp = File(dir, "madeena-state.tmp")
            val bak = File(dir, "madeena-state.bak")
            FileOutputStream(tmp).use { o ->
                o.write(json.toByteArray(Charsets.UTF_8))
                o.flush()
                o.fd.sync()
            }
            if (f.exists()) {
                if (bak.exists()) bak.delete()
                f.renameTo(bak)
            }
            tmp.renameTo(f)
        } catch (_: Exception) {
            false
        }
    }

    @Suppress("DEPRECATION")
    fun loadState(): String {
        try {
            val s = rs(FileInputStream(File(a.filesDir, "madeena-state.json")))
            if (s.startsWith("{")) return s
        } catch (_: Exception) {
        }
        try {
            val s = rs(FileInputStream(File(a.filesDir, "madeena-state.bak")))
            if (s.startsWith("{")) return s
        } catch (_: Exception) {
        }
        try {
            val s = if (Build.VERSION.SDK_INT >= 29) {
                val u = docUri()
                if (u != null) rs(a.contentResolver.openInputStream(u)!!) else ""
            } else {
                rs(FileInputStream(File(File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOCUMENTS), "Madeena"), "madeena-backup.json")))
            }
            if (s.startsWith("{")) return s
        } catch (_: Exception) {
        }
        return ""
    }

    @Suppress("DEPRECATION")
    fun saveDocBackup(json: String?): Boolean {
        if (json == null || json.length < 2) return false
        return try {
            val data = json.toByteArray(Charsets.UTF_8)
            val o: OutputStream? = if (Build.VERSION.SDK_INT >= 29) {
                var u = docUri()
                if (u == null) {
                    val v = ContentValues().apply {
                        put(MediaStore.MediaColumns.DISPLAY_NAME, "madeena-backup.json")
                        put(MediaStore.MediaColumns.MIME_TYPE, "application/json")
                        put(MediaStore.MediaColumns.RELATIVE_PATH, "Documents/Madeena")
                    }
                    u = a.contentResolver.insert(MediaStore.Files.getContentUri("external"), v)
                }
                if (u == null) null else a.contentResolver.openOutputStream(u, "wt")
            } else {
                val d = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOCUMENTS), "Madeena")
                if (!d.exists() && !d.mkdirs()) return false
                FileOutputStream(File(d, "madeena-backup.json"))
            }
            if (o == null) return false
            o.use {
                it.write(data)
                it.flush()
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    @Suppress("DEPRECATION")
    fun saveVaultFile(name: String?, mime: String?, base64: String?): Boolean {
        if (name == null || base64 == null) return false
        var out: OutputStream? = null
        var uri: Uri? = null
        return try {
            val data = Base64.decode(base64, Base64.DEFAULT)
            val safeName = name.replace("/", "_").replace("\\", "_")
            if (Build.VERSION.SDK_INT >= 29) {
                val values = ContentValues().apply {
                    put(MediaStore.Downloads.DISPLAY_NAME, safeName)
                    put(MediaStore.Downloads.MIME_TYPE, mime ?: "application/octet-stream")
                    put(MediaStore.Downloads.IS_PENDING, 1)
                }
                uri = a.contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values) ?: return false
                out = a.contentResolver.openOutputStream(uri) ?: throw IOException("Output stream unavailable")
                out.write(data)
                out.flush()
                out.close()
                out = null
                values.clear()
                values.put(MediaStore.Downloads.IS_PENDING, 0)
                a.contentResolver.update(uri, values, null, null)
                true
            } else {
                val dir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
                if (!dir.exists() && !dir.mkdirs()) return false
                val target = File(dir, safeName)
                out = FileOutputStream(target)
                out.write(data)
                out.flush()
                out.close()
                out = null
                true
            }
        } catch (_: Exception) {
            try { uri?.let { a.contentResolver.delete(it, null, null) } } catch (_: Exception) {}
            false
        } finally {
            try { out?.close() } catch (_: Exception) {}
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
