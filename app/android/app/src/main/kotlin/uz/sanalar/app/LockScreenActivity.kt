package uz.sanalar.app

import android.app.Activity
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.RelativeSizeSpan
import android.text.style.StyleSpan
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewTreeObserver
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.Space
import android.widget.TextClock
import android.widget.TextView
import androidx.core.content.res.ResourcesCompat
import org.json.JSONObject
import java.util.Calendar
import kotlin.math.abs

class LockScreenActivity : Activity() {
    companion object {
        @Volatile
        @JvmField
        var showing = false

        @Volatile
        @JvmField
        var resumed = false

        @JvmField
        var expanded = false

        // lk_bg.jpg geometry (px): mosque artwork + its glow ends at ~y=1040 of 2576.
        private const val BG_W = 1449f
        private const val BG_H = 2576f
        private const val BG_MOSQUE_BOTTOM = 1040f

        private fun setRow(row: View, open: Boolean) {
            row.findViewById<View>(R.id.tl_card).visibility = if (open) View.VISIBLE else View.GONE
            val dot = row.findViewWithTag<View>("dot")
            if (dot != null) dot.visibility = if (open) View.GONE else View.VISIBLE
        }
    }

    private lateinit var root: LinearLayout
    private lateinit var tvTitle: TextView
    private lateinit var tvProg: TextView
    private lateinit var tvDate: TextView
    private var lastSv: ScrollView? = null
    private var keepY = -1
    private var peek = false
    private val dotRows = ArrayList<View>()
    private val allRows = ArrayList<View>()
    private var fold: Runnable? = null
    private lateinit var chev: ImageView
    private lateinit var content: FrameLayout
    private var rcv: BroadcastReceiver? = null
    private var leaving = false
    private var pendingOpen = false
    private var lastSig = ""
    private val tickH = Handler(Looper.getMainLooper())
    private val tickR = object : Runnable {
        override fun run() {
            try {
                val sn = TimelineWidget.snap(this@LockScreenActivity)
                val cu = TimelineWidget.current(this@LockScreenActivity, sn)
                val sig = "${TimelineWidget.todayKey()}|${cu.key}|${cu.skipKey}|${cu.text}"
                if (sig != lastSig) {
                    lastSig = sig
                    render()
                }
            } catch (_e: Throwable) { Store.log(_e) }
            tickH.postDelayed(this, 30000)
        }
    }

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density + 0.5f).toInt()

    @Suppress("DEPRECATION")
    private fun col(id: Int): Int = resources.getColor(id)

    @Suppress("DEPRECATION")
    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        showing = true
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true)
            setTurnScreenOn(false)
        } else {
            window.addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED)
        }
        val w = window
        try {
            w.setBackgroundDrawable(ColorDrawable(0xFF0A1224.toInt()))
        } catch (_e: Throwable) { Store.log(_e) }
        try {
            w.addFlags(WindowManager.LayoutParams.FLAG_DRAWS_SYSTEM_BAR_BACKGROUNDS)
            w.statusBarColor = Color.TRANSPARENT
            w.navigationBarColor = Color.TRANSPARENT
            if (Build.VERSION.SDK_INT >= 29) {
                w.isStatusBarContrastEnforced = false
                w.isNavigationBarContrastEnforced = false
            }
            w.decorView.systemUiVisibility = (View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                or View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION)
        } catch (_e: Throwable) { Store.log(_e) }
        build()
        rcv = object : BroadcastReceiver() {
            override fun onReceive(c: Context, i: Intent?) {
                done(pendingOpen)
            }
        }
        val f = IntentFilter(Intent.ACTION_USER_PRESENT)
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(rcv, f, Context.RECEIVER_NOT_EXPORTED)
        else registerReceiver(rcv, f)
    }

    @Suppress("DEPRECATION")
    private fun build() {
        val outer = FrameLayout(this).apply { setBackgroundColor(0xFF0A1224.toInt()) }
        // Wallpaper: centerCrop keeps the mosque undistorted on any aspect ratio.
        val bg = ImageView(this).apply {
            scaleType = ImageView.ScaleType.CENTER_CROP
            setImageResource(R.drawable.lk_bg)
        }
        outer.addView(bg, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT))

        root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14), dp(8), dp(14), dp(8))
        }
        outer.addView(root, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT))
        outer.setOnApplyWindowInsetsListener { _, ins ->
            root.setPadding(
                dp(14) + ins.systemWindowInsetLeft,
                dp(8) + ins.systemWindowInsetTop,
                dp(14) + ins.systemWindowInsetRight,
                dp(8) + ins.systemWindowInsetBottom
            )
            ins
        }

        // Clock + date: top-left, above the mosque (never overlapping it).
        val clk = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.START
            setPadding(dp(10), dp(2), 0, 0)
        }
        val tc = TextClock(this).apply {
            format12Hour = "HH:mm"
            format24Hour = "HH:mm"
            setTextColor(0xFFF6E7C6.toInt())
            textSize = 64f
            includeFontPadding = false
            letterSpacing = 0.04f
            setShadowLayer(dp(16).toFloat(), 0f, dp(2).toFloat(), 0xCC05080F.toInt())
            typeface = try {
                ResourcesCompat.getFont(this@LockScreenActivity, R.font.tl_clock)
            } catch (_: Throwable) {
                null
            } ?: Typeface.create("sans-serif-light", Typeface.NORMAL)
        }
        val accent = View(this).apply {
            background = GradientDrawable(
                GradientDrawable.Orientation.LEFT_RIGHT,
                intArrayOf(0xFFE3B866.toInt(), 0x00E3B866)
            ).apply { cornerRadius = dp(2).toFloat() }
        }
        tvDate = TextView(this).apply {
            setTextColor(0xFFE6CD9E.toInt())
            textSize = 23f
            letterSpacing = 0.03f
            typeface = try {
                ResourcesCompat.getFont(this@LockScreenActivity, R.font.tl_date)
            } catch (_: Throwable) {
                null
            } ?: Typeface.create("serif", Typeface.ITALIC)
            setShadowLayer(dp(8).toFloat(), 0f, dp(1).toFloat(), 0xCC05080F.toInt())
            gravity = Gravity.START
        }
        clk.addView(tc, LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT))
        clk.addView(accent, LinearLayout.LayoutParams(dp(96), dp(3)).apply {
            topMargin = dp(3)
            bottomMargin = dp(2)
            leftMargin = dp(4)
        })
        clk.addView(tvDate, LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply {
            leftMargin = dp(4)
        })
        root.addView(clk, LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply {
            gravity = Gravity.START
        })

        // Spacer pushes everything else below the mosque artwork.
        val gap = Space(this)
        root.addView(gap, LinearLayout.LayoutParams(1, dp(8)))
        outer.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ ->
            val w = outer.width
            val h = outer.height
            if (w > 0 && h > 0 && clk.bottom > 0) {
                val scale = maxOf(w / BG_W, h / BG_H)
                val offY = (h - BG_H * scale) / 2f
                val mosqueBottom = offY + BG_MOSQUE_BOTTOM * scale
                val want = (mosqueBottom - clk.bottom).toInt().coerceIn(dp(8), h / 2)
                if (gap.layoutParams.height != want) {
                    gap.post {
                        gap.layoutParams = LinearLayout.LayoutParams(1, want)
                    }
                }
            }
        }

        val sal = TextView(this).apply {
            text = "Alloohumma solli 'alaa Muhammadin va a'laa aali Muhammad"
            setTextColor(0xFFFFF0DC.toInt())
            textSize = 18f
            setTypeface(null, Typeface.BOLD)
            gravity = Gravity.CENTER
            setShadowLayer(dp(8).toFloat(), 0f, dp(1).toFloat(), 0xE63A1E0C.toInt())
            setPadding(dp(14), dp(10), dp(14), dp(10))
            background = GradientDrawable().apply {
                setColor(0x33222A37)
                setStroke(dp(2), 0xFFE8A064.toInt())
                cornerRadius = dp(24).toFloat()
            }
        }
        root.addView(sal, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT))

        val head = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(18), dp(6), dp(6), dp(6))
            background = GradientDrawable().apply {
                setColor(0xF2F7E6D3.toInt())
                cornerRadius = dp(24).toFloat()
            }
        }
        tvTitle = TextView(this).apply {
            setTextColor(col(R.color.tl_tx))
            textSize = 17f
            setTypeface(null, Typeface.BOLD)
            maxLines = 2
            gravity = Gravity.CENTER
        }
        head.addView(tvTitle, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))

        tvProg = TextView(this).apply {
            setTextColor(col(R.color.tl_ac))
            textSize = 13f
            setTypeface(null, Typeface.BOLD)
            setPadding(dp(12), dp(4), dp(12), dp(4))
        }
        chev = ImageView(this).apply {
            setPadding(dp(6), dp(4), dp(6), dp(4))
            setOnClickListener {
                expanded = !expanded
                render()
            }
        }
        head.addView(chev, LinearLayout.LayoutParams(dp(44), dp(36)))
        val hp = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply {
            topMargin = dp(8)
            bottomMargin = dp(8)
        }
        root.addView(head, hp)

        content = FrameLayout(this)
        root.addView(content, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f))

        val pp = LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply {
            gravity = Gravity.RIGHT
            rightMargin = dp(6)
            bottomMargin = dp(6)
        }
        tvProg.background = GradientDrawable().apply {
            setColor(0xF2F7E6D3.toInt())
            cornerRadius = dp(16).toFloat()
        }
        root.addView(tvProg, pp)

        val btn = TextView(this).apply {
            text = "Qulfdan ochish"
            gravity = Gravity.CENTER
            textSize = 17f
            setTypeface(null, Typeface.BOLD)
            setTextColor(col(R.color.tl_on_ac))
            background = GradientDrawable().apply {
                setColor(col(R.color.tl_ac))
                cornerRadius = dp(30).toFloat()
            }
            setOnClickListener { unlock(false) }
        }
        val bp = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(58)).apply {
            topMargin = dp(12)
            bottomMargin = dp(6)
        }
        root.addView(btn, bp)

        setContentView(outer)
        outer.requestApplyInsets()
    }

    override fun onResume() {
        super.onResume()
        resumed = true
        lastSv = null
        peek = false
        render()
        tickH.removeCallbacks(tickR)
        tickH.postDelayed(tickR, 30000)
    }

    override fun onPause() {
        resumed = false
        tickH.removeCallbacks(tickR)
        super.onPause()
    }

    override fun onNewIntent(i: Intent?) {
        super.onNewIntent(i)
        leaving = false
        render()
    }

    override fun onDestroy() {
        showing = false
        resumed = false
        try {
            rcv?.let { unregisterReceiver(it) }
        } catch (_e: Throwable) { Store.log(_e) }
        super.onDestroy()
    }

    @Suppress("DEPRECATION")
    private fun unlock(openApp: Boolean) {
        pendingOpen = openApp
        try {
            val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
            if (km == null || !km.isKeyguardLocked) {
                done(openApp)
                return
            }
            if (Build.VERSION.SDK_INT >= 26) {
                km.requestDismissKeyguard(this, object : KeyguardManager.KeyguardDismissCallback() {
                    override fun onDismissSucceeded() {
                        done(openApp)
                    }
                })
            } else {
                window.addFlags(WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD)
            }
        } catch (_: Throwable) {
            done(openApp)
        }
    }

    private fun done(openApp: Boolean) {
        if (leaving) return
        leaving = true
        try {
            val i = if (openApp) Intent(this, MainActivity::class.java)
            else Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(i)
        } catch (_e: Throwable) { Store.log(_e) }
        finish()
    }

    private fun tick(key: String) {
        try {
            TimelineWidget.toggle(this, key)
            TimelineWidget.updateAll(this)
            MainActivity.emitGlobalEvent("hmWidApply", emptyMap())
        } catch (_e: Throwable) { Store.log(_e) }
        render()
    }

    private fun skipCur(key: String) {
        try {
            TimelineWidget.skip(this, key)
            TimelineWidget.updateAll(this)
        } catch (_e: Throwable) { Store.log(_e) }
        render()
    }

    private fun render() {
        val s = TimelineWidget.snap(this)
        var prog = ""
        try {
            if (TimelineWidget.fresh(s) && s?.optJSONArray("rows") != null) {
                val rows = s.optJSONArray("rows")!!
                var tot = 0
                var dn = 0
                for (i in 0 until rows.length()) {
                    val r = rows.getJSONObject(i)
                    if (r.optString("k").isEmpty()) continue
                    tot++
                    if (r.optInt("x", 0) == 1) dn++
                }
                if (tot > 0) prog = "$dn / $tot"
            }
        } catch (_e: Throwable) { Store.log(_e) }
        val d = Calendar.getInstance()
        val wd = arrayOf("yakshanba", "dushanba", "seshanba", "chorshanba", "payshanba", "juma", "shanba")
        val mn = arrayOf(
            "yanvar", "fevral", "mart", "aprel", "may", "iyun",
            "iyul", "avgust", "sentabr", "oktabr", "noyabr", "dekabr"
        )
        tvDate.text = "${wd[d.get(Calendar.DAY_OF_WEEK) - 1].replaceFirstChar { it.uppercase() }}, ${d.get(Calendar.DAY_OF_MONTH)}-${mn[d.get(Calendar.MONTH)]}"
        tvTitle.text = "Bismillahir Rohmanir Rohiym"
        tvProg.text = "Vazifalar $prog"
        tvProg.visibility = if (prog.isNotEmpty()) View.VISIBLE else View.GONE
        chev.setImageResource(if (expanded) R.drawable.tl_chev_up else R.drawable.tl_chev_down)
        keepY = if (expanded && lastSv != null) lastSv!!.scrollY else -1
        lastSv = null
        content.removeAllViews()
        if (expanded) renderList(s) else renderOne(s)
    }

    private fun renderOne(s: JSONObject?) {
        val cu = TimelineWidget.current(this, s)
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setBackgroundResource(R.drawable.tl_card_cur)
            setPadding(dp(24), dp(16), dp(10), dp(16))
            setOnClickListener {
                expanded = true
                render()
            }
        }
        val colLayout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_VERTICAL
        }
        if (cu.sec.isNotEmpty()) {
            colLayout.addView(TextView(this).apply {
                text = cu.sec
                setTextColor(col(R.color.tl_ac))
                textSize = 16f
                setTypeface(null, Typeface.BOLD)
            })
        }
        colLayout.addView(TextView(this).apply {
            text = cu.text
            maxLines = 3
            ellipsize = android.text.TextUtils.TruncateAt.END
            setTextColor(col(R.color.tl_tx))
            textSize = 28f
            setTypeface(null, Typeface.BOLD)
            setPadding(0, dp(4), 0, 0)
        })
        if (cu.sub.isNotEmpty()) {
            colLayout.addView(TextView(this).apply {
                text = cu.sub
                setTextColor(col(R.color.tl_mu))
                textSize = 16f
                setPadding(0, dp(6), 0, 0)
            })
        }
        if (cu.skipKey.isNotEmpty()) {
            val pill = TextView(this).apply {
                text = "O’tkazib yuborish"
                setTextColor(col(R.color.tl_ac))
                textSize = 15f
                setTypeface(null, Typeface.BOLD)
                gravity = Gravity.CENTER_VERTICAL
                setBackgroundResource(R.drawable.tl_skip_bg)
                setCompoundDrawablesWithIntrinsicBounds(R.drawable.tl_skip_ic, 0, 0, 0)
                compoundDrawablePadding = dp(8)
                setPadding(dp(16), dp(8), dp(20), dp(8))
                setOnClickListener { skipCur(cu.skipKey) }
            }
            colLayout.addView(pill, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dp(14) })
        }
        card.addView(colLayout, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))
        if (cu.key.isNotEmpty() || cu.done) {
            val ck = ImageView(this).apply {
                setImageResource(if (cu.done) R.drawable.tl_ck_on else R.drawable.tl_ck_off)
                setPadding(dp(18), dp(18), dp(18), dp(18))
                setOnClickListener {
                    if (cu.key.isNotEmpty()) tick(cu.key)
                    else {
                        expanded = true
                        render()
                    }
                }
            }
            card.addView(ck, LinearLayout.LayoutParams(dp(76), dp(76)))
        }
        val lp = FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.MATCH_PARENT,
            FrameLayout.LayoutParams.WRAP_CONTENT,
            Gravity.CENTER_VERTICAL
        ).apply {
            leftMargin = dp(2)
            rightMargin = dp(2)
        }
        content.addView(card, lp)
    }

    private fun renderList(s: JSONObject?) {
        fold?.let { tickH.removeCallbacks(it) }
        dotRows.clear()
        allRows.clear()
        val sv = object : ScrollView(this) {
            override fun dispatchTouchEvent(e: MotionEvent): Boolean {
                when (e.actionMasked) {
                    MotionEvent.ACTION_DOWN -> {
                        fold?.let { tickH.removeCallbacks(it) }
                        if (!peek) showAll(this, true, rowAt(e.y + scrollY))
                    }
                    MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> foldLater(this)
                }
                return super.dispatchTouchEvent(e)
            }
        }.apply { isVerticalScrollBarEnabled = false }

        val list = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, dp(110), 0, dp(160))
        }
        sv.addView(list, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.WRAP_CONTENT))
        content.addView(sv, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT))

        val inf = layoutInflater
        if (s == null || !TimelineWidget.fresh(s)) {
            addInfo(
                list,
                if (s == null) "Timeline bo’sh. Ilovani bir marta oching."
                else "Yangi kun boshlandi. Yangilash uchun ilovani oching."
            )
            return
        }
        val a = s.optJSONArray("rows") ?: return
        val pick = TimelineWidget.current(this, s).key
        val n = Calendar.getInstance()
        val nm = n.get(Calendar.HOUR_OF_DAY) * 60 + n.get(Calendar.MINUTE)
        var curSec = -1
        var anyM = false
        try {
            for (i in 0 until a.length()) {
                val o = a.getJSONObject(i)
                if ("s" == o.optString("ty") && o.optInt("m", -1) >= 0) {
                    anyM = true
                    if (o.optInt("m") <= nm) curSec = i
                }
            }
            var focus: View? = null
            for (i in 0 until a.length()) {
                val o = a.getJSONObject(i)
                val sec = "s" == o.optString("ty")
                val text = o.optString("t")
                val sub = o.optString("u")
                val key = o.optString("k")
                val st = o.optString("s")
                val done = o.optInt("x", 0) == 1
                var cur = o.optInt("c", 0) == 1
                if (sec && anyM) cur = (i == curSec)
                if (pick.isNotEmpty()) cur = (key == pick)

                val v = inf.inflate(if (sec) R.layout.tl_item_sec else R.layout.tl_item_task, list, false)
                val name = v.findViewById<TextView>(R.id.tl_name)
                val sb = SpannableStringBuilder(if (sec) text else TimelineService.short(text))
                if (sec) {
                    if (sub.isNotEmpty()) {
                        val a2 = sb.length + 1
                        sb.append("\n").append(sub)
                        sb.setSpan(RelativeSizeSpan(0.7f), a2, sb.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                        sb.setSpan(StyleSpan(Typeface.NORMAL), a2, sb.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                    }
                } else {
                    TimelineService.applyStyle(sb, st, done)
                    if (sub.isNotEmpty()) {
                        val a2 = sb.length + 1
                        sb.append("\n").append(sub)
                        sb.setSpan(RelativeSizeSpan(0.8f), a2, sb.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                    }
                }
                name.text = sb
                name.setTextColor(col(if (done) R.color.tl_mu else R.color.tl_tx))
                val hot = cur && !done
                v.findViewById<View>(R.id.tl_card).setBackgroundResource(
                    if (sec) (if (hot) R.drawable.tl_sec_cur else R.drawable.tl_sec)
                    else (if (hot) R.drawable.tl_card_cur else R.drawable.tl_card)
                )
                val ck = v.findViewById<ImageView>(R.id.tl_ck)
                if (key.isEmpty()) {
                    ck.visibility = View.GONE
                } else {
                    ck.setImageResource(if (done) R.drawable.tl_ck_on else R.drawable.tl_ck_off)
                    ck.setOnClickListener { tick(key) }
                }
                if (cur && focus == null) focus = v
                try {
                    (v as FrameLayout).getChildAt(0).setBackgroundColor(0xFFC9804F.toInt())
                } catch (_e: Throwable) { Store.log(_e) }
                allRows.add(v)
                if (!sec && !hot) {
                    val dot = View(this).apply {
                        background = GradientDrawable().apply {
                            shape = GradientDrawable.OVAL
                            setColor(if (done) col(R.color.tl_mu) else 0xFFC9804F.toInt())
                        }
                    }
                    val dlp = FrameLayout.LayoutParams(dp(13), dp(13), Gravity.CENTER).apply {
                        topMargin = dp(12)
                        bottomMargin = dp(12)
                    }
                    val holder = FrameLayout(this).apply {
                        addView(dot, dlp)
                        tag = "dot"
                    }
                    (v as FrameLayout).addView(
                        holder,
                        FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.WRAP_CONTENT)
                    )
                    dotRows.add(v)
                    setRow(v, peek)
                }
                list.addView(v)
            }
            lastSv = sv
            if (peek) foldLater(sv)
            // Aylantirish joyi birinchi kadr chizilishidan OLDIN tiklanadi. sv.post bilan qilinsa,
            // ro'yxat bir lahza tepasidan ko'rinib, ekran "miltillab" ketardi.
            val y = keepY
            val f = focus
            sv.viewTreeObserver.addOnPreDrawListener(object : ViewTreeObserver.OnPreDrawListener {
                override fun onPreDraw(): Boolean {
                    sv.viewTreeObserver.removeOnPreDrawListener(this)
                    if (y >= 0) sv.scrollTo(0, y)
                    else if (f != null) sv.scrollTo(0, maxOf(0, f.top + f.height / 2 - sv.height / 2))
                    return true
                }
            })
        } catch (_e: Throwable) { Store.log(_e) }
    }

    private fun rowAt(y: Float): View? {
        var best: View? = null
        var bd = Float.MAX_VALUE
        for (v in allRows) {
            val d = abs((v.top + v.bottom) / 2f - y)
            if (d < bd) {
                bd = d
                best = v
            }
        }
        return best
    }

    private fun showAll(sv: ScrollView, open: Boolean, anchor: View?) {
        peek = open
        val old = if (anchor == null) 0 else (anchor.top + anchor.bottom) / 2 - sv.scrollY
        for (v in dotRows) setRow(v, open)
        if (anchor == null) return
        sv.viewTreeObserver.addOnPreDrawListener(object : ViewTreeObserver.OnPreDrawListener {
            override fun onPreDraw(): Boolean {
                sv.viewTreeObserver.removeOnPreDrawListener(this)
                val now = (anchor.top + anchor.bottom) / 2 - sv.scrollY
                sv.scrollBy(0, now - old)
                return true
            }
        })
    }

    private fun foldLater(sv: ScrollView) {
        fold?.let { tickH.removeCallbacks(it) }
        val r = Runnable {
            if (peek) showAll(sv, false, rowAt(sv.scrollY + sv.height / 2f))
        }
        fold = r
        tickH.postDelayed(r, 10000)
    }

    private fun addInfo(list: LinearLayout, msg: String) {
        list.addView(TextView(this).apply {
            text = msg
            setTextColor(col(R.color.tl_mu))
            textSize = 16f
            setPadding(dp(16), dp(24), dp(16), dp(24))
        })
    }
}
