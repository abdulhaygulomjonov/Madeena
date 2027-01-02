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

    }

    // Qulf ekrani dizayni har doim tungi ranglarda.
    override fun attachBaseContext(c: Context) {
        val cfg = android.content.res.Configuration(c.resources.configuration)
        cfg.uiMode = (cfg.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK.inv()) or
            android.content.res.Configuration.UI_MODE_NIGHT_YES
        super.attachBaseContext(c.createConfigurationContext(cfg))
    }

    private lateinit var root: LinearLayout
    private lateinit var tvTitle: TextView
    private lateinit var tvProg: TextView
    private lateinit var prayers: LinearLayout
    private lateinit var barBox: LinearLayout
    private lateinit var tvDate: TextView
    internal var lastSv: ScrollView? = null
    internal var keepY = -1
    private lateinit var chev: ImageView
    internal lateinit var content: FrameLayout
    private var rcv: BroadcastReceiver? = null
    private var leaving = false
    private var pendingOpen = false
    private var lastSig = ""
    internal val tickH = Handler(Looper.getMainLooper())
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

    internal fun dp(v: Int): Int = (v * resources.displayMetrics.density + 0.5f).toInt()

    @Suppress("DEPRECATION")
    internal fun col(id: Int): Int = resources.getColor(id)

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
            w.setBackgroundDrawable(ColorDrawable(0xFF0C1613.toInt()))
        } catch (_e: Throwable) { Store.log(_e) }
        try {
            w.addFlags(WindowManager.LayoutParams.FLAG_DRAWS_SYSTEM_BAR_BACKGROUNDS)
            w.statusBarColor = Color.TRANSPARENT
            w.navigationBarColor = Color.TRANSPARENT
            if (Build.VERSION.SDK_INT >= 29) {
                w.isStatusBarContrastEnforced = false
                w.isNavigationBarContrastEnforced = false
            }
            if (Build.VERSION.SDK_INT >= 30) {
                w.setDecorFitsSystemWindows(false)
            } else {
                @Suppress("DEPRECATION")
                w.decorView.systemUiVisibility = (View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                    or View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                    or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION)
            }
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
        val outer = FrameLayout(this).apply { setBackgroundColor(0xFF0C1613.toInt()) }
        outer.background = GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM,
            intArrayOf(0xFF1D332C.toInt(), 0xFF14241F.toInt(), 0xFF0C1613.toInt()))
        root = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        outer.addView(root, FrameLayout.LayoutParams(-1, -1))
        outer.setOnApplyWindowInsetsListener { _, ins ->
            root.setPadding(ins.systemWindowInsetLeft, ins.systemWindowInsetTop,
                ins.systemWindowInsetRight, ins.systemWindowInsetBottom)
            ins
        }
        fun label(size: Float, color: Int) = TextView(this).apply {
            textSize = size
            setTextColor(color)
            gravity = Gravity.CENTER
        }
        fun lp(top: Int, side: Int = 24, h: Int = -2) = LinearLayout.LayoutParams(-1, h).apply {
            setMargins(dp(side), dp(top), dp(side), 0)
        }
        val tc = TextClock(this).apply {
            format12Hour = "HH:mm"
            format24Hour = "HH:mm"
            textSize = 68f
            setTextColor(col(R.color.tl_tx))
            setTypeface(null, Typeface.BOLD)
            gravity = Gravity.CENTER
            includeFontPadding = false
        }
        root.addView(tc, lp(40))
        tvDate = label(18f, col(R.color.tl_mu))
        root.addView(tvDate, lp(6))
        root.addView(label(14f, col(R.color.tl_mu)).apply {
            text = "Alloohumma solli 'alaa Muhammadin\nva a'laa aali Muhammad"
        }, lp(16))
        prayers = LinearLayout(this)
        root.addView(prayers, lp(18, 16))

        val head = LinearLayout(this).apply {
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(16), 0, dp(10), 0)
            setBackgroundResource(R.drawable.tl_card)
            setOnClickListener {
                expanded = !expanded
                render()
            }
        }
        tvTitle = label(15f, col(R.color.tl_tx)).apply { gravity = Gravity.START }
        head.addView(tvTitle, LinearLayout.LayoutParams(0, -2, 1f))
        chev = ImageView(this).apply { setPadding(dp(6), dp(6), dp(6), dp(6)) }
        head.addView(chev, LinearLayout.LayoutParams(dp(36), dp(36)))
        root.addView(head, lp(20, 24, dp(46)))

        content = FrameLayout(this)
        root.addView(content, LinearLayout.LayoutParams(-1, 0, 1f).apply {
            setMargins(dp(24), dp(14), dp(24), dp(8))
        })

        val bottom = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(col(R.color.tl_bg))
            setPadding(dp(24), dp(12), dp(24), dp(14))
        }
        val pr = LinearLayout(this)
        pr.addView(label(14f, col(R.color.tl_mu)).apply {
            text = "Vazifalar"
            gravity = Gravity.START
        }, LinearLayout.LayoutParams(0, -2, 1f))
        tvProg = label(14f, col(R.color.tl_ac))
        pr.addView(tvProg)
        bottom.addView(pr)
        barBox = LinearLayout(this).apply { setBackgroundColor(col(R.color.tl_line)) }
        bottom.addView(barBox, LinearLayout.LayoutParams(-1, dp(5)).apply { topMargin = dp(8) })
        bottom.addView(label(16f, col(R.color.tl_gold)).apply {
            text = "Qulfdan ochish"
            setTypeface(null, Typeface.BOLD)
            background = GradientDrawable().apply {
                setColor(0x2ED8B467)
                setStroke(dp(1), 0x66D8B467)
                cornerRadius = dp(28).toFloat()
            }
            setOnClickListener { unlock(false) }
        }, LinearLayout.LayoutParams(-1, dp(52)).apply { topMargin = dp(16) })
        root.addView(bottom, LinearLayout.LayoutParams(-1, -2))

        setContentView(outer)
        outer.requestApplyInsets()
    }

    // Namoz bo'limlari nuqtali chiziqda; hozirgisi yashil.
    private fun renderPrayers(s: JSONObject?) {
        prayers.removeAllViews()
        val a = s?.optJSONArray("rows") ?: return
        val secs = (0 until a.length()).mapNotNull { a.optJSONObject(it) }.filter { it.optString("ty") == "s" }
        val now = Calendar.getInstance().let { it.get(Calendar.HOUR_OF_DAY) * 60 + it.get(Calendar.MINUTE) }
        val names = listOf("Bomdod", "Quyosh", "Peshin", "Asr", "Shom", "Xufton")
        // Vaqt bo'lim tagidagi "HH:mm" matnidan olinadi.
        val times = names.map { n ->
            val u = secs.firstOrNull { it.optString("t").startsWith(n) }?.optString("u") ?: ""
            Regex("(\\d{1,2}):(\\d{2})").find(u)?.destructured?.let { (h, m) -> h.toInt() * 60 + m.toInt() } ?: -1
        }
        val cur = times.indexOfLast { it in 0..now }
        names.forEachIndexed { i, name ->
            val c = col(if (i == cur) R.color.tl_ac else R.color.tl_gold)
            val item = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER_HORIZONTAL
            }
            item.addView(View(this).apply {
                background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(c) }
            }, LinearLayout.LayoutParams(dp(10), dp(10)))
            item.addView(TextView(this).apply {
                text = name
                textSize = 11f
                maxLines = 1
                gravity = Gravity.CENTER
                setTextColor(if (i == cur) c else col(R.color.tl_mu))
                setPadding(0, dp(8), 0, 0)
            })
            prayers.addView(item, LinearLayout.LayoutParams(0, -2, 1f))
        }
    }

    override fun onResume() {
        super.onResume()
        resumed = true
        lastSv = null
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

    internal fun done(openApp: Boolean) {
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

    internal fun tick(key: String) {
        try {
            TimelineWidget.toggle(this, key)
            TimelineWidget.updateAll(this)
            MainActivity.emitGlobalEvent("hmWidApply", emptyMap())
        } catch (_e: Throwable) { Store.log(_e) }
        render()
    }

    internal fun skipCur(key: String) {
        try {
            TimelineWidget.skip(this, key)
            TimelineWidget.updateAll(this)
        } catch (_e: Throwable) { Store.log(_e) }
        render()
    }

    internal fun render() {
        val s = TimelineWidget.snap(this)
        var prog = ""
        try {
            val rows = if (TimelineWidget.fresh(s)) s?.optJSONArray("rows") else null
            if (rows != null) {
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
        tvProg.text = prog.replace("/", " / ")
        val n = prog.split("/").mapNotNull { it.trim().toFloatOrNull() }
        val f = if (n.size == 2) n[0] / n[1] else 0f
        barBox.removeAllViews()
        for ((color, w) in listOf(R.color.tl_gold to f / 2, R.color.tl_ac to f / 2, R.color.tl_line to 1f - f)) {
            barBox.addView(View(this).apply { setBackgroundColor(col(color)) }, LinearLayout.LayoutParams(0, -1, w))
        }
        renderPrayers(if (TimelineWidget.fresh(s)) s else null)
        chev.setImageResource(if (expanded) R.drawable.tl_chev_up else R.drawable.tl_chev_down)
        keepY = if (expanded) (lastSv?.scrollY ?: -1) else -1
        lastSv = null
        content.removeAllViews()
        if (expanded) renderList(s) else renderOne(s)
    }

    internal fun addInfo(list: LinearLayout, msg: String) {
        list.addView(TextView(this).apply {
            text = msg
            setTextColor(col(R.color.tl_mu))
            textSize = 16f
            setPadding(dp(16), dp(24), dp(16), dp(24))
        })
    }
}
