package uz.sanalar.app

import android.app.NotificationManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.PowerManager
import android.provider.Settings

/**
 * Ruxsat oynasi: Madeena ichidagi "Ruxsat berish" tugmasi bosilganda tegishli sozlama sahifasi
 * qisqa muddat (4 daqiqa) himoyadan ozod qilinadi.
 */
object PermGate {
    @JvmStatic
    fun granted(c: Context, w: String?): Boolean {
        try {
            if ("a11y" == w) return Blk.a11y(c)
            if ("notif" == w) {
                var ok = Notif.canShow(c, null)
                if (Build.VERSION.SDK_INT >= 33 &&
                    c.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                ) {
                    ok = false
                }
                return ok
            }
            if ("overlay" == w) return Build.VERSION.SDK_INT < 23 || Settings.canDrawOverlays(c)
            if ("exact" == w) return Build.VERSION.SDK_INT < 31 || Store.am(c).canScheduleExactAlarms()
            if ("fsi" == w) {
                return Build.VERSION.SDK_INT < 34 ||
                    (c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).canUseFullScreenIntent()
            }
            if ("battery" == w) {
                return Build.VERSION.SDK_INT < 23 ||
                    (c.getSystemService(Context.POWER_SERVICE) as PowerManager).isIgnoringBatteryOptimizations(c.packageName)
            }
        } catch (_: Throwable) {
        }
        return false
    }

    @JvmStatic
    fun open(c: Context, which: String?) {
        try {
            Store.p(c).edit()
                .putString("pg_which", which ?: "")
                .putLong("pg_until", System.currentTimeMillis() + 240000L)
                .apply()
        } catch (_: Throwable) {
        }
    }

    @JvmStatic
    fun active(c: Context): Boolean {
        return try {
            val p = Store.p(c)
            val now = System.currentTimeMillis()
            var u = p.getLong("pg_until", 0)
            if (u <= now) return false
            val w = p.getString("pg_which", "")
            if (granted(c, w) && u > now + 4000) {
                u = now + 4000
                p.edit().putLong("pg_until", u).apply()
            }
            u > now
        } catch (_: Throwable) {
            false
        }
    }
}
