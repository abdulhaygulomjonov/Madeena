package uz.sanalar.app

import android.content.Context
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.provider.Settings
import org.json.JSONArray
import org.json.JSONObject
import java.util.Arrays
import java.util.Calendar
import java.util.TreeSet

object Sess {
    const val GRACE = 20000L

    @Volatile
    @JvmField
    var askUp = false

    private var cfgRaw: String? = null
    private var cfgObj = JSONObject()
    private var grayOn = false

    @JvmStatic
    fun p(c: Context): SharedPreferences = Store.p(c)

    @Synchronized
    @JvmStatic
    fun cfg(c: Context): JSONObject {
        val s = p(c).getString("sx_cfg", "{}") ?: "{}"
        if (s != cfgRaw) {
            cfgObj = try {
                JSONObject(s)
            } catch (_: Exception) {
                JSONObject()
            }
            cfgRaw = s
        }
        return cfgObj
    }

    @JvmStatic
    fun flag(c: Context, k: String, d: Boolean): Boolean = cfg(c).optInt(k, if (d) 1 else 0) == 1

    @JvmStatic
    fun set(c: Context, k: String): Set<String> {
        val s = HashSet<String>()
        val a = cfg(c).optJSONArray(k)
        if (a != null) for (i in 0 until a.length()) s.add(a.optString(i))
        return s
    }

    @JvmStatic
    fun askOn(c: Context): Boolean = flag(c, "ask", true)

    @JvmStatic
    fun mindful(c: Context): Int = cfg(c).optInt("mindful", 0).coerceIn(0, 30)

    @JvmStatic
    fun opts(c: Context): LongArray {
        val a = cfg(c).optJSONArray("opts")
        val l = ArrayList<Long>()
        if (a != null) {
            var i = 0
            while (i < a.length() && l.size < 8) {
                val m = a.optInt(i, 0)
                if (m in 1..600) l.add(m * 60000L)
                i++
            }
        }
        if (l.isEmpty()) {
            for (m in intArrayOf(1, 2, 5, 10, 15, 30, 60)) l.add(m * 60000L)
        }
        return l.toLongArray()
    }

    @JvmStatic
    fun relevant(c: Context): Boolean {
        val o = cfg(c)
        return o.optInt("ask", 1) == 1 || o.optInt("shorts", 0) == 1 || o.optInt("sites", 0) == 1 ||
            o.optInt("mono", 0) == 1 || hasBlocks(c)
    }

    @JvmStatic
    fun hasBlocks(c: Context): Boolean {
        val sp = p(c)
        return "{}" != sp.getString("sx_tb", "{}") || "[]" != sp.getString("sx_sch", "[]")
    }

    @JvmStatic
    fun sPkg(c: Context): String = p(c).getString("sx_pkg", "") ?: ""

    @JvmStatic
    fun sUntil(c: Context): Long = p(c).getLong("sx_until", 0)

    @JvmStatic
    fun sTotal(c: Context): Long = p(c).getLong("sx_total", 0)

    @JvmStatic
    fun sLeft(c: Context): Long = p(c).getLong("sx_left", 0)

    @JvmStatic
    fun start(c: Context, pkg: String, ms: Long) {
        val now = System.currentTimeMillis()
        p(c).edit()
            .putString("sx_pkg", pkg)
            .putLong("sx_until", now + ms)
            .putLong("sx_total", ms)
            .putLong("sx_left", 0)
            .apply()
    }

    @JvmStatic
    fun markLeft(c: Context) {
        p(c).edit().putLong("sx_left", System.currentTimeMillis()).apply()
    }

    @JvmStatic
    fun clearLeft(c: Context) {
        p(c).edit().putLong("sx_left", 0).apply()
    }

    @JvmStatic
    fun endSession(c: Context) {
        p(c).edit().putString("sx_pkg", "").putLong("sx_until", 0).putLong("sx_left", 0).apply()
    }

    @JvmStatic
    fun valid(c: Context, pkg: String, now: Long): Boolean {
        if (pkg != sPkg(c) || now >= sUntil(c)) return false
        val l = sLeft(c)
        return l == 0L || now - l <= GRACE
    }

    @JvmStatic
    fun tb(c: Context): JSONObject {
        return try {
            JSONObject(p(c).getString("sx_tb", "{}") ?: "{}")
        } catch (_: Exception) {
            JSONObject()
        }
    }

    @JvmStatic
    fun blockFor(c: Context, pkg: String, ms: Long) {
        try {
            val o = tb(c)
            val now = System.currentTimeMillis()
            val u = if (ms <= 0) Long.MAX_VALUE else now + ms
            if (o.optLong(pkg, 0) > u && o.optLong(pkg, 0) > now) return
            o.put(pkg, u)
            pruneInto(o, now)
            p(c).edit().putString("sx_tb", o.toString()).apply()
        } catch (_: Exception) {
        }
    }

    private fun pruneInto(o: JSONObject, now: Long) {
        val dead = ArrayList<String>()
        val it = o.keys()
        while (it.hasNext()) {
            val k = it.next()
            if (o.optLong(k, 0) <= now) dead.add(k)
        }
        for (k in dead) o.remove(k)
    }

    @JvmStatic
    fun unblock(c: Context, pkg: String): Boolean {
        return try {
            val o = tb(c)
            if (o.optLong(pkg, 0) != Long.MAX_VALUE) return false
            o.remove(pkg)
            p(c).edit().putString("sx_tb", o.toString()).apply()
            true
        } catch (_: Exception) {
            false
        }
    }

    @JvmStatic
    fun tbActive(c: Context): String {
        val o = tb(c)
        pruneInto(o, System.currentTimeMillis())
        return o.toString()
    }

    @JvmStatic
    fun sch(c: Context): JSONArray {
        return try {
            JSONArray(p(c).getString("sx_sch", "[]") ?: "[]")
        } catch (_: Exception) {
            JSONArray()
        }
    }

    private fun inWindow(s: JSONObject, cal: Calendar): Boolean {
        val st = s.optInt("s", 0)
        val en = s.optInt("e", 0)
        val now = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        val dow = cal.get(Calendar.DAY_OF_WEEK) - 1
        val d = s.optJSONArray("d")
        val days = BooleanArray(7)
        if (d == null || d.length() == 0) {
            Arrays.fill(days, true)
        } else {
            for (i in 0 until d.length()) {
                val x = d.optInt(i, -1)
                if (x in 0..6) days[x] = true
            }
        }
        if (st == en) return false
        if (st < en) return days[dow] && now >= st && now < en
        if (now >= st) return days[dow]
        if (now < en) return days[(dow + 6) % 7]
        return false
    }

    private fun untilEnd(s: JSONObject, cal: Calendar): Long {
        val en = s.optInt("e", 0)
        val now = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        var diff = en - now
        if (diff <= 0) diff += 24 * 60
        return System.currentTimeMillis() + diff * 60000L
    }

    @JvmStatic
    fun covers(s: JSONObject, pkg: String): Boolean {
        val pk = s.optJSONArray("p") ?: return false
        var all = false
        var inside = false
        for (i in 0 until pk.length()) {
            val x = pk.optString(i)
            if ("*" == x) all = true else if (x == pkg) inside = true
        }
        if (inside) return true
        if (!all) return false
        val ex = s.optJSONArray("x")
        if (ex != null) {
            for (i in 0 until ex.length()) if (pkg == ex.optString(i)) return false
        }
        return true
    }

    @JvmStatic
    fun schedActiveNow(s: JSONObject): Boolean = inWindow(s, Calendar.getInstance())

    @JvmStatic
    fun blockedUntil(c: Context, pkg: String, now: Long): Long {
        var r = 0L
        try {
            val t = tb(c).optLong(pkg, 0)
            if (t > now) r = t
            val a = sch(c)
            if (a.length() > 0) {
                val cal = Calendar.getInstance()
                for (i in 0 until a.length()) {
                    val s = a.optJSONObject(i)
                    if (s != null && covers(s, pkg) && inWindow(s, cal)) {
                        r = maxOf(r, untilEnd(s, cal))
                    }
                }
            }
        } catch (_: Exception) {
        }
        return r
    }

    private fun canon(s: JSONObject): String {
        val b = StringBuilder()
        b.append(s.optString("id")).append('|').append(s.optInt("s")).append('|').append(s.optInt("e")).append('|')
        val d = TreeSet<String>()
        val pk = TreeSet<String>()
        val x = TreeSet<String>()
        s.optJSONArray("d")?.let { a -> for (i in 0 until a.length()) d.add(a.optInt(i).toString()) }
        s.optJSONArray("p")?.let { a -> for (i in 0 until a.length()) pk.add(a.optString(i)) }
        s.optJSONArray("x")?.let { a -> for (i in 0 until a.length()) x.add(a.optString(i)) }
        return b.append(d).append(pk).append(x).toString()
    }

    @JvmStatic
    fun schedSave(c: Context, json: String): String {
        return try {
            val nw = JSONArray(json)
            val old = sch(c)
            val cal = Calendar.getInstance()
            for (i in 0 until old.length()) {
                val o = old.optJSONObject(i)
                if (o == null || !inWindow(o, cal)) continue
                var same = false
                for (j in 0 until nw.length()) {
                    val n = nw.optJSONObject(j)
                    if (n != null && canon(n) == canon(o)) same = true
                }
                if (!same) return "locked"
            }
            p(c).edit().putString("sx_sch", nw.toString()).apply()
            "ok"
        } catch (_: Exception) {
            "err"
        }
    }

    @JvmStatic
    fun monoOk(c: Context): Boolean {
        return c.checkCallingOrSelfPermission("android.permission.WRITE_SECURE_SETTINGS") == PackageManager.PERMISSION_GRANTED
    }

    @JvmStatic
    fun gray(c: Context, on: Boolean) {
        if (on == grayOn) return
        try {
            val cr = c.contentResolver
            if (on) {
                Settings.Secure.putInt(cr, "accessibility_display_daltonizer", 0)
                Settings.Secure.putInt(cr, "accessibility_display_daltonizer_enabled", 1)
            } else {
                Settings.Secure.putInt(cr, "accessibility_display_daltonizer_enabled", 0)
            }
            grayOn = on
        } catch (_: Throwable) {
        }
    }
}
