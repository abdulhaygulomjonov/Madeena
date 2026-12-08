package uz.sanalar.app

import android.content.ComponentName
import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import android.os.SystemClock
import android.provider.Settings
import org.json.JSONArray
import java.security.MessageDigest
import java.security.SecureRandom

object Blk {
    const val MAXW = 365L * 24 * 3600 * 1000
    const val MINW = 60000L
    const val REL_MS = 40L * 24 * 60 * 60 * 1000

    @JvmStatic
    fun waitMs(c: Context): Long {
        val w = p(c).getLong("blk_wait", 24L * 3600 * 1000)
        return w.coerceIn(MINW, MAXW)
    }

    @JvmStatic
    fun p(c: Context): SharedPreferences = Store.p(c)

    @JvmStatic
    fun purgeOld(c: Context) {
        try {
            p(c).edit()
                .putBoolean("blk_on", false)
                .putLong("blk_req", 0)
                .remove("blk_hash")
                .remove("blk_salt")
                .remove("blk_pkgs")
                .putBoolean("al_on", false)
                .putLong("al_req", 0)
                .putBoolean("sb_on", false)
                .putBoolean("sb_novpn", false)
                .putLong("rel_start", 0)
                .apply()
        } catch (_: Throwable) {
        }
    }

    @JvmStatic
    fun on(c: Context): Boolean = false

    @JvmStatic
    fun pkgs(c: Context): Set<String> = HashSet()

    @JvmStatic
    fun savePkgs(c: Context, s: Set<String>) {
        val a = JSONArray()
        for (x in s) a.put(x)
        p(c).edit().putString("blk_pkgs", a.toString()).apply()
    }

    @JvmStatic
    fun hash(salt: String, pw: String): String {
        return try {
            val md = MessageDigest.getInstance("SHA-256")
            val b = md.digest("$salt:$pw".toByteArray(Charsets.UTF_8))
            val sb = StringBuilder()
            for (x in b) sb.append(String.format("%02x", x))
            sb.toString()
        } catch (_: Exception) {
            ""
        }
    }

    @JvmStatic
    fun pwOk(c: Context, pw: String?): Boolean {
        val sp = p(c)
        val salt = sp.getString("blk_salt", "") ?: ""
        return pw != null && salt.isNotEmpty() && hash(salt, pw) == sp.getString("blk_hash", "x")
    }

    @JvmStatic
    fun setPw(c: Context, pw: String) {
        val r = ByteArray(12)
        SecureRandom().nextBytes(r)
        val sb = StringBuilder()
        for (x in r) sb.append(String.format("%02x", x))
        val salt = sb.toString()
        p(c).edit().putString("blk_salt", salt).putString("blk_hash", hash(salt, pw)).apply()
    }

    @JvmStatic
    fun a11y(c: Context): Boolean {
        try {
            val s = Settings.Secure.getString(
                c.contentResolver,
                Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
            ) ?: return false
            val me = ComponentName(c, BlkService::class.java).flattenToString()
            val me2 = ComponentName(c, BlkService::class.java).flattenToShortString()
            for (x in s.split(":")) {
                if (x.equals(me, ignoreCase = true) || x.equals(me2, ignoreCase = true)) return true
            }
        } catch (_: Exception) {
        }
        return false
    }

    @JvmStatic
    fun boot(c: Context): Int {
        return try {
            if (Build.VERSION.SDK_INT >= 24) {
                Settings.Global.getInt(c.contentResolver, Settings.Global.BOOT_COUNT, 0)
            } else 0
        } catch (_: Exception) {
            0
        }
    }

    @JvmStatic
    fun reqAt(c: Context): Long = p(c).getLong("blk_req", 0)

    @JvmStatic
    fun requestOff(c: Context) {
        if (reqAt(c) != 0L) return
        p(c).edit()
            .putLong("blk_req", System.currentTimeMillis())
            .putLong("blk_req_el", SystemClock.elapsedRealtime())
            .putInt("blk_req_boot", boot(c))
            .apply()
    }

    @JvmStatic
    fun cancelOff(c: Context) {
        p(c).edit().putLong("blk_req", 0).apply()
    }

    @JvmStatic
    fun relLockStart(c: Context) {
        val sp = p(c)
        if (sp.getLong("rel_start", 0) != 0L) return
        sp.edit()
            .putLong("rel_start", System.currentTimeMillis())
            .putLong("rel_start_el", SystemClock.elapsedRealtime())
            .putInt("rel_boot", boot(c))
            .apply()
    }

    @JvmStatic
    fun relLeftMs(c: Context): Long {
        val sp = p(c)
        val st = sp.getLong("rel_start", 0)
        if (st == 0L) return 0
        var left = REL_MS - (System.currentTimeMillis() - st)
        if (sp.getInt("rel_boot", -1) == boot(c) && boot(c) != 0) {
            val left2 = REL_MS - (SystemClock.elapsedRealtime() - sp.getLong("rel_start_el", 0))
            if (left2 > left) left = left2
        }
        return maxOf(0L, left)
    }

    @JvmStatic
    fun remaining(c: Context): Long {
        val r = reqAt(c)
        if (r == 0L) return -1
        val sp = p(c)
        var left = waitMs(c) - (System.currentTimeMillis() - r)
        if (sp.getInt("blk_req_boot", -1) == boot(c) && boot(c) != 0) {
            val left2 = waitMs(c) - (SystemClock.elapsedRealtime() - sp.getLong("blk_req_el", 0))
            if (left2 > left) left = left2
        }
        return maxOf(0L, left)
    }
}
