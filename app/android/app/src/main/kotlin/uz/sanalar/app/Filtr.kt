package uz.sanalar.app

import android.content.Context
import android.content.SharedPreferences
import android.os.SystemClock
import org.json.JSONArray
import org.json.JSONObject
import java.util.Locale

object Filtr {
    class Res {
        @JvmField var text: String = ""
        @JvmField var pos: Int = 0
    }

    private var wRaw: String? = null
    private var wList: List<String> = ArrayList()
    private var wFold: List<String> = ArrayList()
    private var wUser: List<String> = ArrayList()
    private val BUILTIN = emptyArray<String>()

    @Volatile
    private var wChk: Long = 0

    @Volatile
    private var wDirty = true

    @JvmStatic
    fun p(c: Context): SharedPreferences = Store.p(c)

    @JvmStatic
    fun on(c: Context): Boolean = false

    @JvmStatic
    fun waitMs(c: Context): Long =
        p(c).getLong("al_wait", 24L * 3600 * 1000).coerceIn(Blk.MINW, Blk.MAXW)

    @Synchronized
    @JvmStatic
    fun words(c: Context): List<String> {
        val now = SystemClock.uptimeMillis()
        if (!wDirty && now - wChk < 1500) return wList
        wChk = now
        wDirty = false
        val s = p(c).getString("al_words", "[]") ?: "[]"
        if (s != wRaw) {
            val l = ArrayList<String>()
            try {
                val a = JSONArray(s)
                for (i in 0 until a.length()) {
                    val x = a.optString(i, "").trim()
                    if (x.isNotEmpty()) l.add(x)
                }
            } catch (_: Exception) {
            }
            wUser = ArrayList(l)
            for (b in BUILTIN) addUniq(l, b)
            val fl = ArrayList<String>()
            for (x in l) fl.add(fold(x))
            wFold = fl
            wList = l
            wRaw = s
        }
        return wList
    }

    @Synchronized
    @JvmStatic
    fun userWords(c: Context): List<String> {
        words(c)
        return ArrayList(wUser)
    }

    @JvmStatic
    fun setWords(c: Context, json: String): String {
        return try {
            val a = JSONArray(json)
            val out = ArrayList<String>()
            var i = 0
            while (i < a.length() && out.size < 10000) {
                val x = a.optString(i, "").trim().lowercase(Locale.ROOT)
                if (x.length in 1..60) addUniq(out, x)
                i++
            }
            if (on(c)) for (x in userWords(c)) addUniq(out, x)
            val o = JSONArray()
            for (x in out) o.put(x)
            p(c).edit().putString("al_words", o.toString()).apply()
            wDirty = true
            "ok"
        } catch (_: Exception) {
            "err"
        }
    }

    private fun addUniq(l: MutableList<String>, x: String) {
        val f = fold(x)
        for (y in l) if (fold(y) == f) return
        l.add(x)
    }

    @JvmStatic
    fun enable(c: Context, pw: String?, w: Long): String {
        if (!Blk.a11y(c)) return "a11y"
        p(c).edit().putBoolean("al_on", true).putLong("al_req", 0).apply()
        return "ok"
    }

    @JvmStatic
    fun pwOk(c: Context, pw: String?): Boolean {
        val sp = p(c)
        val salt = sp.getString("al_salt", "") ?: ""
        return pw != null && salt.isNotEmpty() && Blk.hash(salt, pw) == sp.getString("al_hash", "x")
    }

    @JvmStatic
    fun reqAt(c: Context): Long = p(c).getLong("al_req", 0)

    @JvmStatic
    fun requestOff(c: Context, pw: String?): String {
        if (!on(c)) return "ok"
        if (!pwOk(c, pw)) return "bad_pw"
        if (reqAt(c) == 0L) {
            p(c).edit()
                .putLong("al_req", System.currentTimeMillis())
                .putLong("al_req_el", SystemClock.elapsedRealtime())
                .putInt("al_req_boot", Blk.boot(c))
                .apply()
        }
        return "ok"
    }

    @JvmStatic
    fun cancelOff(c: Context) {
        p(c).edit().putLong("al_req", 0).apply()
    }

    @JvmStatic
    fun remaining(c: Context): Long {
        val r = reqAt(c)
        if (r == 0L) return -1
        val sp = p(c)
        var left = waitMs(c) - (System.currentTimeMillis() - r)
        if (sp.getInt("al_req_boot", -1) == Blk.boot(c) && Blk.boot(c) != 0) {
            val left2 = waitMs(c) - (SystemClock.elapsedRealtime() - sp.getLong("al_req_el", 0))
            if (left2 > left) left = left2
        }
        return maxOf(0L, left)
    }

    @JvmStatic
    fun off(c: Context, pw: String?): String = if (on(c)) "locked" else "ok"

    @JvmStatic
    fun state(c: Context): JSONObject {
        val o = JSONObject()
        try {
            val w = JSONArray()
            for (x in userWords(c)) w.put(x)
            o.put("on", on(c))
                .put("a11y", Blk.a11y(c))
                .put("left", remaining(c))
                .put("wait", waitMs(c))
                .put("words", w)
                .put("hits", p(c).getInt("al_hits", 0))
        } catch (_: Exception) {
        }
        return o
    }

    @JvmStatic
    fun hit(c: Context) {
        val sp = p(c)
        sp.edit().putInt("al_hits", sp.getInt("al_hits", 0) + 1).apply()
    }

    @JvmStatic
    fun fold(s: String): String {
        val a = s.toCharArray()
        for (i in a.indices) {
            val ch = a[i]
            a[i] = if (isApos(ch)) '\'' else ch.lowercaseChar()
        }
        return String(a)
    }

    @JvmStatic
    fun isApos(ch: Char): Boolean {
        return when (ch) {
            '\'', '`', '\u00b4', '\u2018', '\u2019', '\u201b', '\u2032', '\u2035',
            '\u02b9', '\u02bb', '\u02bc', '\u02bd', '\u02be', '\u02bf',
            '\u02c8', '\u02ca', '\u02cb', '\u055a', '\uff07', '\uff40' -> true
            else -> false
        }
    }

    private fun wholeAt(f: String, i: Int, n: Int): Boolean =
        boundBefore(f, i) && boundAfter(f, i + n)

    @JvmStatic
    fun find(c: Context, text: String?): String? {
        val ws: List<String>
        val fws: List<String>
        synchronized(Filtr::class.java) {
            ws = words(c)
            fws = wFold
        }
        if (ws.isEmpty() || text == null || text.length < 2) return null
        val f = fold(text)
        val fl = f.length
        for (k in fws.indices) {
            val fw = fws[k]
            val n = fw.length
            if (n == 0 || n > fl) continue
            var from = 0
            while (from <= fl) {
                val i = f.indexOf(fw, from)
                if (i < 0) break
                if (wholeAt(f, i, n)) return ws[k]
                from = i + 1
            }
        }
        return null
    }

    private fun boundBefore(s: String, i: Int): Boolean {
        if (i <= 0) return true
        val ch = s[i - 1]
        if (Character.isLetterOrDigit(ch)) return false
        return !(ch == '\'' && i - 2 >= 0 && Character.isLetterOrDigit(s[i - 2]))
    }

    private fun boundAfter(s: String, e: Int): Boolean {
        if (e >= s.length) return true
        val ch = s[e]
        if (Character.isLetterOrDigit(ch)) return false
        return !(ch == '\'' && e + 1 < s.length && Character.isLetterOrDigit(s[e + 1]))
    }

    @JvmStatic
    fun erase(c: Context, text: String?): Res? {
        val ws = words(c)
        if (ws.isEmpty() || text.isNullOrEmpty()) return null
        var t: String = text
        var f = fold(text)
        var pos = -1
        var any = false
        for (pass in 0 until 3) {
            var ch = false
            for (w in ws) {
                val fw = fold(w)
                if (fw.isEmpty()) continue
                var from = 0
                while (from <= f.length) {
                    val i = f.indexOf(fw, from)
                    if (i < 0) break
                    if (!wholeAt(f, i, fw.length)) {
                        from = i + 1
                        continue
                    }
                    val e = i + fw.length
                    t = t.substring(0, i) + t.substring(e)
                    f = f.substring(0, i) + f.substring(e)
                    if (i > 0 && i < t.length && t[i - 1] == ' ' && t[i] == ' ') {
                        t = t.substring(0, i) + t.substring(i + 1)
                        f = f.substring(0, i) + f.substring(i + 1)
                    } else if (i == 0 && t.isNotEmpty() && t[0] == ' ') {
                        t = t.substring(1)
                        f = f.substring(1)
                    }
                    if (pos < 0 || i < pos) pos = i
                    any = true
                    ch = true
                    from = i
                }
            }
            if (!ch) break
        }
        if (!any) return null
        return Res().apply {
            this.text = t
            this.pos = pos.coerceIn(0, t.length)
        }
    }
}
