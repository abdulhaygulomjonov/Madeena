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

internal fun NativeApi.notifSettings() {
    a.runOnUiThread {
        try {
            a.startActivity(
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, a.packageName)
            )
        } catch (_e: Exception) { Store.log(_e) }
    }
}

internal fun NativeApi.appList(): String {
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

internal fun NativeApi.appIcon(pkg: String?): String {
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
        val drawable = d ?: pm.getApplicationIcon(pkg) ?: return ""
        val sz = 120
        val bm = Bitmap.createBitmap(sz, sz, Bitmap.Config.ARGB_8888)
        val cv = Canvas(bm)
        drawable.setBounds(0, 0, sz, sz)
        drawable.draw(cv)
        val bo = ByteArrayOutputStream()
        bm.compress(Bitmap.CompressFormat.PNG, 100, bo)
        bm.recycle()
        val r = "data:image/png;base64," + Base64.encodeToString(bo.toByteArray(), Base64.NO_WRAP)
        synchronized(icCache) { icCache[pkg] = r }
        r
    } catch (e: Exception) { Store.log(e); 
        ""
    }
}

internal fun NativeApi.openA11y() {
    try {
        a.startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    } catch (_e: Exception) { Store.log(_e) }
}

internal fun NativeApi.winBg(css: String) {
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
internal fun NativeApi.bar(top: String, topLight: Boolean, bot: String, botLight: Boolean) {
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

internal fun NativeApi.isHome(): Boolean = MainActivity.HOME

internal fun NativeApi.homeDefault(): Boolean {
    return try {
        val h = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        val r = a.packageManager.resolveActivity(h, PackageManager.MATCH_DEFAULT_ONLY)
        r?.activityInfo != null && a.packageName == r.activityInfo.packageName
    } catch (e: Exception) { Store.log(e); 
        false
    }
}

internal fun NativeApi.unlockNow() {
    afterUnlock {
        try {
            (a as? MainActivity)?.lkUnlocked()
        } catch (_e: Throwable) { Store.log(_e) }
    }
}

@Suppress("DEPRECATION")
internal fun NativeApi.afterUnlock(go: Runnable) {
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

internal fun NativeApi.launchApp(pkg: String): Boolean {
    return try {
        val i = a.packageManager.getLaunchIntentForPackage(pkg) ?: return false
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        afterUnlock { a.startActivity(i) }
        true
    } catch (e: Exception) { Store.log(e); 
        false
    }
}

internal fun NativeApi.appInfo(pkg: String) {
    try {
        a.startActivity(
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$pkg"))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        )
    } catch (_e: Exception) { Store.log(_e) }
}

internal fun NativeApi.setWall(dataUrl: String?): Boolean {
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
    } catch (e: Exception) { Store.log(e); 
        false
    }
}

internal fun NativeApi.homeSet() {
    try {
        a.startActivity(Intent(Settings.ACTION_HOME_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    } catch (e: Exception) { Store.log(e); 
        try {
            a.startActivity(Intent(Settings.ACTION_MANAGE_DEFAULT_APPS_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (_e: Exception) { Store.log(_e) }
    }
}

internal fun NativeApi.shortcuts(pkg: String): String {
    try {
        if (Build.VERSION.SDK_INT >= 25) return shortcutsImpl(pkg)
    } catch (_e: Exception) { Store.log(_e) }
    return "[]"
}

@TargetApi(25)
internal fun NativeApi.shortcutsImpl(pkg: String): String {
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

internal fun NativeApi.startShortcut(pkg: String, id: String): Boolean {
    try {
        if (Build.VERSION.SDK_INT >= 25) return startShortcutImpl(pkg, id)
    } catch (_e: Exception) { Store.log(_e) }
    return false
}

@TargetApi(25)
internal fun NativeApi.startShortcutImpl(pkg: String, id: String): Boolean {
    val la = a.getSystemService(Context.LAUNCHER_APPS_SERVICE) as? LauncherApps ?: return false
    la.startShortcut(pkg, id, null, null, Process.myUserHandle())
    return true
}
