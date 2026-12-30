package uz.sanalar.app

import android.accessibilityservice.AccessibilityService
import android.animation.ValueAnimator
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.DashPathEffect
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.text.TextUtils
import android.util.DisplayMetrics
import android.view.Gravity
import android.view.MotionEvent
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
import kotlin.math.abs
import kotlin.math.roundToInt

class FloatBtn(private val s: AssistService) {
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
        private const val K_SIDE = "ast_side"
        private const val K_Y = "ast_y"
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
                val m = Pattern.compile("rgba?\\(\\s*(\\d+)[ ,]+(\\d+)[ ,]+(\\d+)(?:[ ,/]+([0-9.]+))?\\s*\\)").matcher(v)
                if (m.find()) {
                    val a = m.group(4)?.let { (it.toFloat() * 255f).roundToInt() } ?: 255
                    return Color.argb(a, m.group(1)!!.toInt(), m.group(2)!!.toInt(), m.group(3)!!.toInt())
                }
            } catch (_e: Throwable) { Store.log(_e) }
            return d
        }

        private fun clamp(v: Int, lo: Int, hi: Int): Int = v.coerceIn(lo, hi)
    }

    private val wm = s.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private val hd = Handler(Looper.getMainLooper())
    private val dens = s.resources.displayMetrics.density
    private var running = false
    private var btn: Btn? = null
    private var blp: WindowManager.LayoutParams? = null
    private var panel: FrameLayout? = null
    private var W = 0
    private var H = 0
    private var cAc = 0xFF7B482B.toInt()
    private var cCard = 0xFFFFF9F0.toInt()
    private var cBd = 0xFFE4CCB4.toInt()
    private var cTx = 0xFF14181F.toInt()
    private var cBg = 0xFFF5EADB.toInt()
    private var cMu = 0xFF6F6150.toInt()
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

    private fun dp(v: Float): Int = (v * dens).roundToInt()
    private fun dpf(v: Float): Float = v * dens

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
            val b = Btn(s).apply { contentDescription = "Yordamchi tugma" }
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

    private fun upd() {
        try {
            if (btn != null && blp != null) wm.updateViewLayout(btn, blp)
        } catch (_e: Throwable) { Store.log(_e) }
    }

    private inner class Btn(c: Context) : View(c) {
        private val p = Paint(Paint.ANTI_ALIAS_FLAG)
        private val rf = RectF()
        private var dx = 0f
        private var dy = 0f
        private var sx = 0
        private var sy = 0
        private var moved = false
        private var va: ValueAnimator? = null
        private val idle = Runnable { animate().alpha(0.5f).setDuration(250).start() }

        fun wake() {
            removeCallbacks(idle)
            animate().cancel()
            alpha = 1f
            postDelayed(idle, 3000)
        }

        fun cancel() {
            removeCallbacks(idle)
            va?.cancel()
        }

        override fun onDraw(c: Canvas) {
            val w = width.toFloat()
            val h = height.toFloat()
            val r = dpf(16f)
            rf.set(dpf(0.5f), dpf(0.5f), w - dpf(0.5f), h - dpf(0.5f))
            p.style = Paint.Style.FILL
            p.color = cCard
            c.drawRoundRect(rf, r, r, p)
            p.style = Paint.Style.STROKE
            p.strokeWidth = dpf(1f)
            p.color = cBd
            c.drawRoundRect(rf, r, r, p)
            p.style = Paint.Style.FILL
            p.color = cAc
            c.drawCircle(w / 2f, h / 2f, dpf(16f), p)
            p.color = cCard
            c.drawCircle(w / 2f, h / 2f, dpf(10.5f), p)
        }

        override fun onTouchEvent(e: MotionEvent): Boolean {
            val lp = blp ?: return true
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    dx = e.rawX
                    dy = e.rawY
                    sx = lp.x
                    sy = lp.y
                    moved = false
                    wake()
                    return true
                }
                MotionEvent.ACTION_MOVE -> {
                    val mx = e.rawX - dx
                    val my = e.rawY - dy
                    if (!moved && abs(mx) + abs(my) > dp(8f)) {
                        moved = true
                        removeCallbacks(idle)
                        scaleX = 1.06f
                        scaleY = 1.06f
                        alpha = 1f
                    }
                    if (moved) {
                        lp.x = clamp((sx + mx).toInt(), 0, W - lp.width)
                        lp.y = clamp((sy + my).toInt(), 0, H - lp.height)
                        upd()
                    }
                    return true
                }
                MotionEvent.ACTION_UP -> {
                    scaleX = 1f
                    scaleY = 1f
                    if (moved) endDrag() else openPanel()
                    wake()
                    return true
                }
                MotionEvent.ACTION_CANCEL -> {
                    scaleX = 1f
                    scaleY = 1f
                    if (moved) endDrag()
                    wake()
                    return true
                }
                else -> return true
            }
        }

        private fun endDrag() {
            val lp = blp ?: return
            val cx = lp.x + lp.width / 2
            val side = if (cx < W / 2) 0 else 1
            val yf = (lp.y / H.toFloat()).coerceIn(0f, 1f)
            Store.p(s).edit().putInt(K_SIDE, side).putFloat(K_Y, yf).apply()
            val tx = if (side == 0) dp(6f) else W - lp.width - dp(6f)
            va = ValueAnimator.ofInt(lp.x, tx).apply {
                duration = 160
                addUpdateListener { a ->
                    if (btn == null) return@addUpdateListener
                    lp.x = a.animatedValue as Int
                    upd()
                }
                start()
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun openPanel() {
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

    private fun tile(key: String, text: String, icon: Ic?, textOnly: Boolean): Sq {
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
            val back = Ic(s, BACK).apply {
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
                    val ic = if (d != null) Ic(s, d) else Ic(s, APPS)
                    cells.add(tile("pkg:$pk", o.optString("n", pk), ic, false))
                }
            } catch (_e: Throwable) { Store.log(_e) }
            cells.add(tile("pick", "Qo\u2019shish", Ic(s, PLUS), false))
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
                    cells.add(tile(k, x[1], Ic(s, kd), false))
                } else {
                    val kind = when (k) { "hm" -> HOME; "tl" -> TL; "nt" -> NOTE; else -> APPS }
                    cells.add(tile(k, x[1], Ic(s, kind), false))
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
        val back = Ic(s, BACK).apply {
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
                val ic = if (d != null) Ic(s, d) else Ic(s, APPS)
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

    private inner class Ic : View {
        private val kind: Int
        private val dr: Drawable?
        private val p = Paint(Paint.ANTI_ALIAS_FLAG)

        constructor(c: Context, kind: Int) : super(c) {
            this.kind = kind
            this.dr = null
        }

        constructor(c: Context, d: Drawable) : super(c) {
            this.kind = APP
            this.dr = d
        }

        override fun onDraw(c: Canvas) {
            val w = width.toFloat()
            val h = height.toFloat()
            val sz = minOf(w, h)
            val cx = w / 2f
            val cy = h / 2f
            if (kind == APP && dr != null) {
                val r = sz * 0.5f
                c.save()
                val cl = Path().apply {
                    addRoundRect(RectF(cx - r, cy - r, cx + r, cy + r), sz * 0.24f, sz * 0.24f, Path.Direction.CW)
                }
                c.clipPath(cl)
                dr.setBounds((cx - r).toInt(), (cy - r).toInt(), (cx + r).toInt(), (cy + r).toInt())
                dr.draw(c)
                c.restore()
                return
            }
            if (kind != BACK) {
                p.style = Paint.Style.STROKE
                p.strokeWidth = dpf(if (kind == PLUS) 1.5f else 1f)
                p.color = (cMu and 0x00FFFFFF) or 0x99000000.toInt()
                p.pathEffect = if (kind == PLUS) DashPathEffect(floatArrayOf(dpf(4f), dpf(3f)), 0f) else null
                c.drawCircle(cx, cy, sz / 2f - dpf(1f), p)
                p.pathEffect = null
            }
            c.save()
            val sc = sz * (if (kind == BACK) 0.62f else 0.46f) / 24f
            c.translate(cx, cy)
            c.scale(sc, sc)
            c.translate(-12f, -12f)
            p.style = Paint.Style.STROKE
            p.strokeWidth = if (kind == BACK) 2f else 1.8f
            p.strokeCap = Paint.Cap.ROUND
            p.strokeJoin = Paint.Join.ROUND
            p.color = if (kind == PLUS) cMu else cAc
            val g = Path()
            when (kind) {
                HOME -> {
                    g.moveTo(4f, 11f); g.lineTo(12f, 4f); g.lineTo(20f, 11f)
                    g.lineTo(20f, 20f); g.lineTo(15f, 20f); g.lineTo(15f, 14f)
                    g.lineTo(9f, 14f); g.lineTo(9f, 20f); g.lineTo(4f, 20f); g.close()
                }
                TL -> {
                    g.addRoundRect(RectF(3.5f, 5f, 20.5f, 20f), 3f, 3f, Path.Direction.CW)
                    g.moveTo(3.5f, 10f); g.lineTo(20.5f, 10f)
                    g.moveTo(8f, 3f); g.lineTo(8f, 7f)
                    g.moveTo(16f, 3f); g.lineTo(16f, 7f)
                    g.moveTo(8f, 14f); g.lineTo(12f, 14f)
                }
                APPS -> {
                    g.addRoundRect(RectF(4f, 4f, 10.5f, 10.5f), 1.5f, 1.5f, Path.Direction.CW)
                    g.addRoundRect(RectF(13.5f, 4f, 20f, 10.5f), 1.5f, 1.5f, Path.Direction.CW)
                    g.addRoundRect(RectF(4f, 13.5f, 10.5f, 20f), 1.5f, 1.5f, Path.Direction.CW)
                    g.addRoundRect(RectF(13.5f, 13.5f, 20f, 20f), 1.5f, 1.5f, Path.Direction.CW)
                }
                PLUS -> {
                    g.moveTo(12f, 6f); g.lineTo(12f, 18f)
                    g.moveTo(6f, 12f); g.lineTo(18f, 12f)
                }
                PHONE -> {
                    g.moveTo(5f, 4f); g.lineTo(9f, 4f); g.lineTo(10.5f, 8.5f); g.lineTo(8.5f, 10f)
                    g.cubicTo(9.5f, 12.5f, 11.5f, 14.5f, 14f, 15.5f)
                    g.lineTo(15.5f, 13.5f); g.lineTo(20f, 15f); g.lineTo(20f, 19f)
                    g.cubicTo(11f, 20f, 4f, 13f, 5f, 4f); g.close()
                }
                SMS -> {
                    g.addRoundRect(RectF(4f, 5f, 20f, 16f), 3f, 3f, Path.Direction.CW)
                    g.moveTo(9f, 16f); g.lineTo(9f, 20f); g.lineTo(13f, 16f)
                }
                NOTE -> {
                    g.moveTo(17f, 11f); g.lineTo(17f, 6.5f)
                    g.quadTo(17f, 4f, 14.5f, 4f); g.lineTo(6.5f, 4f)
                    g.quadTo(4f, 4f, 4f, 6.5f); g.lineTo(4f, 17.5f)
                    g.quadTo(4f, 20f, 6.5f, 20f); g.lineTo(10f, 20f)
                    g.moveTo(8f, 9f); g.lineTo(13f, 9f)
                    g.moveTo(8f, 12.5f); g.lineTo(11f, 12.5f)
                    g.moveTo(19.5f, 9f); g.lineTo(21.2f, 10.7f); g.lineTo(14.2f, 17.7f)
                    g.lineTo(11.5f, 18.5f); g.lineTo(12.3f, 15.8f); g.close()
                    g.moveTo(17.8f, 10.7f); g.lineTo(19.5f, 12.4f)
                }
                CAM -> {
                    g.addRoundRect(RectF(3.5f, 7f, 20.5f, 19f), 3f, 3f, Path.Direction.CW)
                    g.moveTo(8.5f, 7f); g.lineTo(10f, 4.5f); g.lineTo(14f, 4.5f); g.lineTo(15.5f, 7f)
                    g.addCircle(12f, 13f, 3.5f, Path.Direction.CW)
                }
                BACK -> {
                    g.moveTo(19f, 12f); g.lineTo(5f, 12f)
                    g.moveTo(11f, 6f); g.lineTo(5f, 12f); g.lineTo(11f, 18f)
                }
            }
            c.drawPath(g, p)
            c.restore()
        }

    }
}
