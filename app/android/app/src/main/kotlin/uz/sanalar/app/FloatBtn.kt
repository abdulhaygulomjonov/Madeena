package uz.sanalar.app

import android.accessibilityservice.AccessibilityService
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.text.TextUtils
import android.util.DisplayMetrics
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject
import java.util.regex.Pattern
import kotlin.math.roundToInt

class FloatBtn(internal val s: AssistService) {
    companion object {
        const val HOME = 1
        const val TL = 2
        const val APPS = 3
        const val PLUS = 4
        const val BACK = 5
        const val APP = 6
        const val PHONE = 7
        const val SMS = 8
        const val CAM = 9
        const val NOTE = 10
        @Volatile @JvmField var pending: String? = null
        @Volatile @JvmField var jsHideUntil: Long = 0

        private const val K_ON = "ast_on"
        internal const val K_SIDE = "ast_side"
        internal const val K_Y = "ast_y"
        private const val K_FAV = "ast_fav"
        private const val K_TH = "ast_th"
        private const val K_INIT = "ast_init"

        @Volatile private var appCache: List<Array<Any?>>? = null
        @Volatile private var appCacheAt: Long = 0
        @Volatile private var appLoading = false

        @JvmStatic
        fun get(c: Context): String {
            val o = JSONObject()
            try {
                val p = Store.p(c)
                val fav = try {
                    JSONArray(p.getString(K_FAV, "[]") ?: "[]")
                } catch (_: Exception) {
                    JSONArray()
                }
                o.put("init", if (p.getBoolean(K_INIT, false)) 1 else 0)
                    .put("on", p.getBoolean(K_ON, true))
                    .put("side", p.getInt(K_SIDE, 1))
                    .put("y", p.getFloat(K_Y, 0.62f).toDouble())
                    .put("fav", fav)
                    .put("a11y", AssistService.enabled(c))
            } catch (_e: Exception) { Store.log(_e) }
            return o.toString()
        }

        @JvmStatic
        fun set(c: Context, json: String?) {
            try {
                val o = JSONObject(json ?: "{}")
                val e = Store.p(c).edit()
                if (o.has("on")) e.putBoolean(K_ON, o.optBoolean("on", true))
                if (o.has("side")) e.putInt(K_SIDE, if (o.optInt("side", 1) == 0) 0 else 1)
                if (o.has("y")) e.putFloat(K_Y, o.optDouble("y", 0.62).coerceIn(0.0, 1.0).toFloat())
                o.optJSONArray("fav")?.let { e.putString(K_FAV, it.toString()) }
                o.optJSONObject("th")?.let { if (it.length() > 0) e.putString(K_TH, it.toString()) }
                e.putBoolean(K_INIT, true).apply()
            } catch (_e: Exception) { Store.log(_e) }
            AssistService.floatRefresh()
        }

        @JvmStatic
        fun active(): Boolean {
            val svc = AssistService.INST ?: return false
            return try {
                Store.p(svc).getBoolean(K_ON, true)
            } catch (_: Throwable) {
                false
            }
        }

        @JvmStatic
        fun jsVis(v: Boolean) {
            jsHideUntil = if (v) 0 else System.currentTimeMillis() + 2500
        }

        @JvmStatic
        fun take(): String {
            val k = pending
            pending = null
            return k ?: ""
        }

        private fun parseCol(vArg: String?, d: Int): Int {
            try {
                val v = vArg?.trim() ?: return d
                if (v.startsWith("#")) return Color.parseColor(v)
                Logic.parseRgba(v)?.let { (a, r, g, b) -> return Color.argb(a, r, g, b) }
            } catch (_e: Throwable) { Store.log(_e) }
            return d
        }

        private fun clamp(v: Int, lo: Int, hi: Int): Int = v.coerceIn(lo, hi)
    }

    private val wm = s.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private val hd = Handler(Looper.getMainLooper())
    private val dens = s.resources.displayMetrics.density
    private var running = false
    internal var btn: FloatHandle? = null
    internal var blp: WindowManager.LayoutParams? = null
    private var panel: FrameLayout? = null
    internal var W = 0
    internal var H = 0
    internal var cAc = 0xFF7B482B.toInt()
    internal var cCard = 0xFFFFF9F0.toInt()
    internal var cBd = 0xFFE4CCB4.toInt()
    private var cTx = 0xFF14181F.toInt()
    private var cBg = 0xFFF5EADB.toInt()
    internal var cMu = 0xFF6F6150.toInt()
    private val sysCache = HashMap<String, Intent?>()
    private var openedAt: Long = 0
    @Volatile private var picking = false

    private val tick = object : Runnable {
        override fun run() {
            try {
                apply()
            } catch (_e: Throwable) { Store.log(_e) }
            if (running) hd.postDelayed(this, 1000)
        }
    }

    internal fun dp(v: Float): Int = (v * dens).roundToInt()
    internal fun dpf(v: Float): Float = v * dens

    fun start() {
        running = true
        hd.removeCallbacks(tick)
        hd.post(tick)
    }

    fun stop() {
        running = false
        hd.removeCallbacks(tick)
        closePanel()
        removeBtn()
    }

    fun refresh() {
        closePanel()
        removeBtn()
        hd.removeCallbacks(tick)
        if (running) hd.post(tick)
    }

    fun reclamp() {
        closePanel()
        if (btn != null) {
            metrics()
            place()
            upd()
        }
    }

    fun windowChanged(pkg: CharSequence?) {
        if (panel == null) return
        if (pkg != null && pkg.toString() == s.packageName) return
        if (System.currentTimeMillis() - openedAt < 1500) return
        closePanel()
    }

    private fun locked(): Boolean {
        return try {
            val km = s.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
            km != null && km.isKeyguardLocked
        } catch (_: Throwable) {
            false
        }
    }

    private fun apply() {
        val want = Store.p(s).getBoolean(K_ON, true) && !locked() && System.currentTimeMillis() >= jsHideUntil
        if (want && btn == null) addBtn()
        else if (!want && btn != null) {
            closePanel()
            removeBtn()
        }
    }

    @Suppress("DEPRECATION")
    private fun metrics() {
        val m = DisplayMetrics()
        wm.defaultDisplay.getRealMetrics(m)
        W = m.widthPixels
        H = m.heightPixels
    }

    private fun loadTheme() {
        try {
            val t = JSONObject(Store.p(s).getString(K_TH, "{}") ?: "{}")
            cAc = parseCol(t.optString("ac", ""), 0xFF7B482B.toInt())
            cCard = parseCol(t.optString("card", ""), 0xFFFFF9F0.toInt())
            cBd = parseCol(t.optString("bd", ""), 0xFFE4CCB4.toInt())
            cTx = parseCol(t.optString("tx", ""), 0xFF14181F.toInt())
            cBg = parseCol(t.optString("bg", ""), 0xFFF5EADB.toInt())
            cMu = parseCol(t.optString("mu", ""), 0xFF6F6150.toInt())
        } catch (_e: Throwable) { Store.log(_e) }
    }

    @Suppress("DEPRECATION")
    private fun addBtn() {
        try {
            metrics()
            loadTheme()
            val sz = dp(54f)
            val b = FloatHandle(this@FloatBtn, s).apply { contentDescription = "Yordamchi tugma" }
            val lp = WindowManager.LayoutParams(
                sz, sz, WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN
                    or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
                PixelFormat.TRANSLUCENT
            ).apply { gravity = Gravity.TOP or Gravity.START }
            btn = b
            blp = lp
            place()
            wm.addView(b, lp)
            b.wake()
        } catch (_: Throwable) {
            btn = null
        }
    }

    private fun removeBtn() {
        try {
            btn?.let {
                it.cancel()
                wm.removeView(it)
            }
        } catch (_e: Throwable) { Store.log(_e) }
        btn = null
    }

    private fun place() {
        val lp = blp ?: return
        val p = Store.p(s)
        val sz = lp.width
        val m = dp(6f)
        val side = p.getInt(K_SIDE, 1)
        val yf = p.getFloat(K_Y, 0.62f)
        lp.x = if (side == 0) m else W - sz - m
        lp.y = clamp((yf * H).toInt(), dp(46f), H - sz - dp(76f))
    }

    internal fun upd() {
        try {
            if (btn != null && blp != null) wm.updateViewLayout(btn, blp)
        } catch (_e: Throwable) { Store.log(_e) }
    }

    @Suppress("DEPRECATION")
    internal fun openPanel() {
        if (panel != null) return
        try {
            openedAt = System.currentTimeMillis()
            sysCache.clear()
            val p = FrameLayout(s).apply {
                setBackgroundColor(Color.argb(82, 43, 29, 23))
                setOnClickListener { closePanel() }
            }
            val lp = WindowManager.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN
                    or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
                PixelFormat.TRANSLUCENT
            )
            panel = p
            fill(false)
            wm.addView(p, lp)
        } catch (_: Throwable) {
            panel = null
        }
    }

    private fun closePanel() {
        picking = false
        val p = panel ?: return
        try {
            wm.removeView(p)
        } catch (_e: Throwable) { Store.log(_e) }
        panel = null
    }

    private fun rr(fill: Int, radiusDp: Float, stroke: Int): GradientDrawable {
        return GradientDrawable().apply {
            setColor(fill)
            cornerRadius = dpf(radiusDp)
            if (stroke != 0) setStroke(dp(1f), stroke)
        }
    }

    private fun label(t: String, sp: Float, bold: Boolean, color: Int): TextView {
        return TextView(s).apply {
            text = t
            textSize = sp
            setTextColor(color)
            gravity = Gravity.CENTER
            if (bold) typeface = Typeface.DEFAULT_BOLD
        }
    }

    private inner class Sq(c: Context) : LinearLayout(c) {
        override fun onMeasure(w: Int, h: Int) {
            super.onMeasure(w, w)
        }
    }

    private inner class Cap(c: Context, private val max: Int) : ScrollView(c) {
        override fun onMeasure(w: Int, h: Int) {
            super.onMeasure(w, MeasureSpec.makeMeasureSpec(max, MeasureSpec.AT_MOST))
        }
    }

    private fun tile(key: String, text: String, icon: FloatIcon?, textOnly: Boolean): Sq {
        val t = Sq(s).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(6f), dp(6f), dp(6f), dp(6f))
            background = rr(cCard, 24f, cBd)
        }
        if (textOnly) {
            t.addView(label(text, 14f, true, cAc))
        } else {
            if (icon != null) t.addView(icon, LinearLayout.LayoutParams(dp(44f), dp(44f)))
            val l = label(text, 11f, true, cAc).apply { maxLines = 2 }
            val lp = LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                topMargin = dp(5f)
            }
            t.addView(l, lp)
        }
        t.isClickable = true
        t.setOnClickListener { act(key) }
        if (key.startsWith("pkg:")) {
            t.isLongClickable = true
            t.setOnLongClickListener {
                removeFav(key.substring(4))
                fill(true)
                true
            }
        }
        return t
    }

    private fun addRow(parent: LinearLayout, row: List<View>) {
        val r = LinearLayout(s).apply { orientation = LinearLayout.HORIZONTAL }
        for (i in 0 until 3) {
            val lp = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply {
                setMargins(dp(5f), dp(5f), dp(5f), dp(5f))
            }
            if (i < row.size) r.addView(row[i], lp)
            else r.addView(View(s), lp)
        }
        parent.addView(r, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
    }

    private fun fill(apps: Boolean) {
        val p = panel ?: return
        p.removeAllViews()
        val bw = minOf(dp(330f), (W * 0.9f).toInt())
        val wrap = LinearLayout(s).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            isClickable = false
        }
        val box = LinearLayout(s).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14f), dp(14f), dp(14f), dp(14f))
            background = rr(cBg, 26f, cBd)
            isClickable = true
        }

        if (apps) {
            warmApps()
            val head = LinearLayout(s).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER_VERTICAL
            }
            val back = FloatIcon(this@FloatBtn, s, BACK).apply {
                isClickable = true
                setOnClickListener { act("main") }
            }
            head.addView(back, LinearLayout.LayoutParams(dp(36f), dp(36f)))
            val tt = label("Ilovalar", 16f, true, cTx)
            val tl = LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                leftMargin = dp(6f)
            }
            head.addView(tt, tl)
            val hl = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                bottomMargin = dp(8f)
            }
            box.addView(head, hl)

            val grid = LinearLayout(s).apply { orientation = LinearLayout.VERTICAL }
            val cells = ArrayList<View>()
            val pm = s.packageManager
            try {
                val fav = JSONArray(Store.p(s).getString(K_FAV, "[]") ?: "[]")
                for (i in 0 until fav.length()) {
                    val o = fav.optJSONObject(i) ?: continue
                    val pk = o.optString("p", "")
                    if (pk.isEmpty() || pm.getLaunchIntentForPackage(pk) == null) continue
                    val d = try { pm.getApplicationIcon(pk) } catch (_: Throwable) { null }
                    val ic = if (d != null) FloatIcon(this@FloatBtn, s, d) else FloatIcon(this@FloatBtn, s, APPS)
                    cells.add(tile("pkg:$pk", o.optString("n", pk), ic, false))
                }
            } catch (_e: Throwable) { Store.log(_e) }
            cells.add(tile("pick", "Qo\u2019shish", FloatIcon(this@FloatBtn, s, PLUS), false))
            var i = 0
            while (i < cells.size) {
                addRow(grid, cells.subList(i, minOf(cells.size, i + 3)))
                i += 3
            }
            val hint = label("Olib tashlash: ilovani bosib turing", 12f, false, cMu).apply { gravity = Gravity.CENTER }
            val hnl = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                topMargin = dp(8f)
            }
            grid.addView(hint, hnl)
            val tileW = (bw - dp(28f) - dp(30f)) / 3
            val capH = minOf(3 * (tileW + dp(10f)), (H * 0.6f).toInt())
            val sv = Cap(s, capH)
            sv.addView(grid, ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
            box.addView(sv, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        } else {
            val L = arrayOf(
                arrayOf("tq", "Tibbul qulub"), arrayOf("ib", "Ibn Sino Academy"), arrayOf("dl", "Daloilul Xayrot"),
                arrayOf("pa", "Ilovalar"), arrayOf("hm", "Home"), arrayOf("nt", "Eslatma"),
                arrayOf("ph", "Telefon"), arrayOf("sm", "SMS"), arrayOf("cm", "Kamera")
            )
            val cells = ArrayList<View>()
            for (x in L) {
                val k = x[0]
                if (k == "tq" || k == "ib" || k == "dl") {
                    cells.add(tile(k, x[1], null, true))
                } else if (k == "ph" || k == "sm" || k == "cm") {
                    val kd = when (k) { "ph" -> PHONE; "sm" -> SMS; else -> CAM }
                    cells.add(tile(k, x[1], FloatIcon(this@FloatBtn, s, kd), false))
                } else {
                    val kind = when (k) { "hm" -> HOME; "tl" -> TL; "nt" -> NOTE; else -> APPS }
                    cells.add(tile(k, x[1], FloatIcon(this@FloatBtn, s, kind), false))
                }
            }
            var i = 0
            while (i < cells.size) {
                addRow(box, cells.subList(i, minOf(cells.size, i + 3)))
                i += 3
            }
        }
        wrap.addView(box, LinearLayout.LayoutParams(bw, ViewGroup.LayoutParams.WRAP_CONTENT))

        if (!apps) {
            val hide = label("Tugmani yashirish", 12f, false, cMu).apply {
                setPadding(dp(16f), dp(8f), dp(16f), dp(8f))
                background = rr(cCard, 14f, cBd)
                isClickable = true
                setOnClickListener { act("hide") }
            }
            val hp = LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                topMargin = dp(10f)
            }
            wrap.addView(hide, hp)
        }
        p.addView(wrap, FrameLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT, Gravity.CENTER))
    }

    private fun loadApps(): List<Array<Any?>> {
        val now = System.currentTimeMillis()
        appCache?.let { if (now - appCacheAt < 120000) return it }
        val out = ArrayList<Array<Any?>>()
        try {
            val pm = s.packageManager
            val q = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
            val seen = HashSet<String>()
            for (r in pm.queryIntentActivities(q, 0)) {
                val pk = r.activityInfo.packageName
                if (pk == s.packageName || !seen.add(pk)) continue
                val lb = r.loadLabel(pm)
                val d = try { r.loadIcon(pm) } catch (_: Throwable) { null }
                out.add(arrayOf(pk, lb?.toString() ?: pk, d))
            }
            out.sortWith { a, b -> (a[1] as String).compareTo(b[1] as String, ignoreCase = true) }
        } catch (_e: Throwable) { Store.log(_e) }
        appCache = out
        appCacheAt = System.currentTimeMillis()
        return out
    }

    private fun warmApps() {
        if (appLoading) return
        appCache?.let { if (System.currentTimeMillis() - appCacheAt < 120000) return }
        appLoading = true
        Thread {
            try { loadApps() } catch (_e: Throwable) { Store.log(_e) }
            appLoading = false
        }.start()
    }

    private fun fillPick() {
        if (panel == null) return
        picking = true
        val c = appCache
        if (c != null) {
            buildPick(c)
            return
        }
        buildPick(null)
        Thread {
            val items = loadApps()
            hd.post { if (panel != null && picking) buildPick(items) }
        }.start()
    }

    private fun removeFav(pk: String) {
        try {
            val p = Store.p(s)
            val fav = JSONArray(p.getString(K_FAV, "[]") ?: "[]")
            val out = JSONArray()
            for (i in 0 until fav.length()) {
                val o = fav.optJSONObject(i)
                if (o != null && pk == o.optString("p", "")) continue
                out.put(o)
            }
            p.edit().putString(K_FAV, out.toString()).putBoolean(K_INIT, true).apply()
        } catch (_e: Throwable) { Store.log(_e) }
    }

    private fun addFav(pk: String, nm: String) {
        try {
            val p = Store.p(s)
            val fav = try {
                JSONArray(p.getString(K_FAV, "[]") ?: "[]")
            } catch (_: Exception) {
                JSONArray()
            }
            for (i in 0 until fav.length()) {
                val o = fav.optJSONObject(i)
                if (o != null && pk == o.optString("p", "")) return
            }
            fav.put(JSONObject().put("p", pk).put("n", nm))
            p.edit().putString(K_FAV, fav.toString()).putBoolean(K_INIT, true).apply()
        } catch (_e: Throwable) { Store.log(_e) }
    }

    private fun buildPick(items: List<Array<Any?>>?) {
        val p = panel ?: return
        p.removeAllViews()
        val bw = minOf(dp(330f), (W * 0.9f).toInt())
        val wrap = LinearLayout(s).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            isClickable = false
        }
        val box = LinearLayout(s).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14f), dp(14f), dp(14f), dp(14f))
            background = rr(cBg, 26f, cBd)
            isClickable = true
        }
        val head = LinearLayout(s).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val back = FloatIcon(this@FloatBtn, s, BACK).apply {
            isClickable = true
            setOnClickListener {
                picking = false
                fill(true)
            }
        }
        head.addView(back, LinearLayout.LayoutParams(dp(36f), dp(36f)))
        val tt = label("Ilova tanlang", 16f, true, cTx)
        val tl = LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
            leftMargin = dp(6f)
        }
        head.addView(tt, tl)
        val hl = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
            bottomMargin = dp(8f)
        }
        box.addView(head, hl)

        val have = HashSet<String>()
        try {
            val fav = JSONArray(Store.p(s).getString(K_FAV, "[]") ?: "[]")
            for (i in 0 until fav.length()) {
                fav.optJSONObject(i)?.let { have.add(it.optString("p", "")) }
            }
        } catch (_e: Throwable) { Store.log(_e) }

        if (items == null) {
            val ld = label("Yuklanmoqda\u2026", 14f, false, cMu).apply {
                setPadding(dp(8f), dp(24f), dp(8f), dp(24f))
            }
            box.addView(ld, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        } else {
            val list = LinearLayout(s).apply { orientation = LinearLayout.VERTICAL }
            var n = 0
            for (it in items) {
                val pk = it[0] as String
                val nm = it[1] as String
                if (have.contains(pk)) continue
                n++
                val row = LinearLayout(s).apply {
                    orientation = LinearLayout.HORIZONTAL
                    gravity = Gravity.CENTER_VERTICAL
                    setPadding(dp(10f), dp(8f), dp(10f), dp(8f))
                    background = rr(cCard, 16f, cBd)
                    isClickable = true
                    setOnClickListener {
                        addFav(pk, nm)
                        picking = false
                        fill(true)
                    }
                }
                val d = it[2] as? Drawable
                val ic = if (d != null) FloatIcon(this@FloatBtn, s, d) else FloatIcon(this@FloatBtn, s, APPS)
                row.addView(ic, LinearLayout.LayoutParams(dp(36f), dp(36f)))
                val lb = TextView(s).apply {
                    text = nm
                    textSize = 15f
                    setTextColor(cTx)
                    isSingleLine = true
                    ellipsize = TextUtils.TruncateAt.END
                }
                val ll = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply {
                    leftMargin = dp(12f)
                }
                row.addView(lb, ll)
                val rl = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                    bottomMargin = dp(6f)
                }
                list.addView(row, rl)
            }
            if (n == 0) {
                val em = label("Qo\u2019shadigan boshqa ilova yo\u2019q", 14f, false, cMu).apply {
                    setPadding(dp(8f), dp(24f), dp(8f), dp(24f))
                }
                list.addView(em, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
            }
            val sv = Cap(s, (H * 0.6f).toInt())
            sv.addView(list, ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
            box.addView(sv, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        }
        wrap.addView(box, LinearLayout.LayoutParams(bw, ViewGroup.LayoutParams.WRAP_CONTENT))
        p.addView(wrap, FrameLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT, Gravity.CENTER))
    }

    private fun act(k: String) {
        try {
            when (k) {
                "pa" -> { fill(true); return }
                "main" -> { fill(false); return }
                "hide" -> {
                    Store.p(s).edit().putBoolean(K_ON, false).apply()
                    closePanel()
                    removeBtn()
                    return
                }
                "pick" -> { fillPick(); return }
            }
            closePanel()
            when {
                k == "hm" -> s.performGlobalAction(AccessibilityService.GLOBAL_ACTION_HOME)
                k == "ph" || k == "sm" || k == "cm" -> sysIntent(k)?.let { launch(it) }
                k == "tq" || k == "ib" -> Site.open(s, if (k == "tq") Site.TQ else Site.IB)
                k == "dl" || k == "nt" || k == "tl" -> {
                    pending = k
                    val i = Intent(s, MainActivity::class.java).putExtra("ast", k)
                    launch(i)
                }
                k.startsWith("pkg:") -> s.packageManager.getLaunchIntentForPackage(k.substring(4))?.let { launch(it) }
            }
        } catch (_e: Throwable) { Store.log(_e) }
    }

    private fun launch(i: Intent) {
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        s.startActivity(i)
    }

    private fun sysIntent(k: String): Intent? {
        if (sysCache.containsKey(k)) return sysCache[k]
        var res: Intent? = null
        try {
            val pm = s.packageManager
            val pk = when (k) {
                "ph" -> arrayOf("com.google.android.dialer", "com.samsung.android.dialer", "com.android.dialer", "com.oplus.dialer", "com.huawei.contacts", "com.android.contacts", "com.asus.contacts", "com.motorola.dialer")
                "sm" -> arrayOf("com.google.android.apps.messaging", "com.samsung.android.messaging", "com.android.mms", "com.android.messaging", "com.huawei.message", "com.oplus.mms", "com.asus.message")
                else -> arrayOf("com.android.camera", "com.android.camera2", "com.oplus.camera", "com.oppo.camera", "com.coloros.camera", "com.google.android.GoogleCamera", "com.sec.android.app.camera", "com.huawei.camera", "com.motorola.camera3", "com.asus.camera")
            }
            for (p in pk) {
                val li = pm.getLaunchIntentForPackage(p)
                if (li != null) { res = li; break }
            }
            if (res == null) {
                val pat = when (k) {
                    "ph" -> "^(telefon|phone|dialer|qo.?ng.?iroqlar?|calls?)$"
                    "sm" -> "^(sms|xabarlar|xabar|messages|messaging|message)$"
                    else -> "^(camera|kamera)$"
                }
                val nm = Pattern.compile(pat, Pattern.CASE_INSENSITIVE)
                val q = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                for (r in pm.queryIntentActivities(q, 0)) {
                    val lb = r.loadLabel(pm)
                    if (nm.matcher(lb.toString().trim()).matches()) {
                        res = pm.getLaunchIntentForPackage(r.activityInfo.packageName)
                        if (res != null) break
                    }
                }
            }
            if (res == null) {
                val f = when (k) {
                    "ph" -> Intent(Intent.ACTION_DIAL)
                    "sm" -> Intent.makeMainSelectorActivity(Intent.ACTION_MAIN, Intent.CATEGORY_APP_MESSAGING)
                    else -> Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA)
                }
                if (pm.resolveActivity(f, 0) != null) res = f
            }
        } catch (_e: Throwable) { Store.log(_e) }
        sysCache[k] = res
        return res
    }

}
