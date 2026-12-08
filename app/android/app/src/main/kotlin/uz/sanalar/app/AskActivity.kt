package uz.sanalar.app

import android.app.Activity
import android.app.AlertDialog
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.text.InputType
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

class AskActivity : Activity() {
    private val h = Handler(Looper.getMainLooper())
    private var pkg = ""
    private var mode = "ask"
    private var launch = false
    private var d = 1f
    private val gated = ArrayList<View>()
    private var left = 0
    private lateinit var breath: TextView

    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        d = resources.displayMetrics.density
        read(intent)
        build()
    }

    override fun onNewIntent(i: Intent) {
        super.onNewIntent(i)
        setIntent(i)
        read(i)
        build()
    }

    override fun onResume() {
        super.onResume()
        Sess.askUp = true
    }

    override fun onPause() {
        Sess.askUp = false
        super.onPause()
    }

    override fun onDestroy() {
        Sess.askUp = false
        h.removeCallbacksAndMessages(null)
        super.onDestroy()
    }

    private fun read(i: Intent) {
        pkg = i.getStringExtra("pkg") ?: ""
        mode = i.getStringExtra("mode") ?: "ask"
        launch = i.getBooleanExtra("launch", false)
    }

    private fun label(): String {
        return try {
            val pm = packageManager
            pm.getApplicationInfo(pkg, 0).loadLabel(pm).toString()
        } catch (_: Exception) {
            pkg
        }
    }

    private fun fmt(ms: Long): String {
        val m = ms / 60000
        if (m >= 60 && m % 60 == 0L) return "${m / 60} soat"
        if (m >= 60) return "${m / 60} soat ${m % 60} daq"
        return "$m daq"
    }

    private fun btn(t: String, primary: Boolean): Button {
        return Button(this).apply {
            text = t
            isAllCaps = false
            setTextColor(Color.parseColor("#FFF8EE"))
            textSize = 16f
            val g = GradientDrawable().apply {
                setColor(Color.parseColor(if (primary) "#7B482B" else "#34404C"))
                cornerRadius = 24 * d
            }
            background = g
            setPadding((14 * d).toInt(), (10 * d).toInt(), (14 * d).toInt(), (10 * d).toInt())
        }
    }

    private fun lp(w: Float): LinearLayout.LayoutParams {
        return LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, w).apply {
            setMargins((4 * d).toInt(), (4 * d).toInt(), (4 * d).toInt(), (4 * d).toInt())
        }
    }

    private fun build() {
        gated.clear()
        h.removeCallbacksAndMessages(null)
        val exp = "expired" == mode
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding((24 * d).toInt(), (56 * d).toInt(), (24 * d).toInt(), (24 * d).toInt())
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(Color.parseColor("#0C121E"), Color.parseColor("#34404C"))
            )
        }

        val nm = TextView(this).apply {
            text = label()
            setTextColor(Color.parseColor("#F1DFCB"))
            textSize = 20f
            gravity = Gravity.CENTER
            isSingleLine = true
        }
        val tt = TextView(this).apply {
            text = if (exp) "Vaqt tugadi" else "Qancha vaqtdan keyin chiqasiz?"
            setTextColor(Color.parseColor("#FFF8EE"))
            textSize = 24f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(0, (14 * d).toInt(), 0, (6 * d).toInt())
        }
        root.addView(nm)
        root.addView(tt)

        val mind = if (exp) 0 else Sess.mindful(this)
        breath = TextView(this).apply {
            setTextColor(Color.parseColor("#B1977E"))
            textSize = 15f
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, (12 * d).toInt())
        }
        root.addView(breath)

        val o = Sess.opts(this)
        var row: LinearLayout? = null
        for (i in o.indices) {
            if (i % 2 == 0) {
                row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
                root.addView(row, LinearLayout.LayoutParams(-1, -2))
            }
            val ms = o[i]
            val bt = btn((if (exp) "Yana " else "") + fmt(ms), true)
            bt.setOnClickListener { choose(ms) }
            gated.add(bt)
            row!!.addView(bt, lp(1f))
            if (i == o.size - 1 && i % 2 == 0) row.addView(View(this), lp(1f))
        }

        val r2 = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        val other = btn("Boshqa…", false).apply { setOnClickListener { custom() } }
        gated.add(other)
        r2.addView(other, lp(1f))
        root.addView(r2, LinearLayout.LayoutParams(-1, -2))

        root.addView(View(this), LinearLayout.LayoutParams(-1, (18 * d).toInt()))
        val ex = btn("Chiqish", false).apply { setOnClickListener { exit(0) } }
        val exb = btn("Chiqish va 5 daqiqa bloklash", false).apply { setOnClickListener { exit(5 * 60000L) } }
        val full = LinearLayout.LayoutParams(-1, -2).apply {
            setMargins((4 * d).toInt(), (4 * d).toInt(), (4 * d).toInt(), (4 * d).toInt())
        }
        root.addView(ex, full)
        root.addView(exb, full)

        val sv = ScrollView(this).apply {
            isFillViewport = true
            addView(root)
        }
        setContentView(sv)

        if (mind > 0) {
            left = mind
            for (v in gated) {
                v.isEnabled = false
                v.alpha = 0.35f
            }
            tickBreath()
        } else {
            breath.text = if (exp) "Yana davom etasizmi yoki chiqasizmi?" else "Ongli tanlang: bu vaqt ichida nima qilmoqchisiz?"
        }
    }

    private fun tickBreath() {
        if (left <= 0) {
            breath.text = "Endi tanlang"
            for (v in gated) {
                v.isEnabled = true
                v.alpha = 1f
            }
            return
        }
        breath.text = "Chuqur nafas oling… $left"
        left--
        h.postDelayed({ tickBreath() }, 1000)
    }

    private fun custom() {
        val et = EditText(this).apply {
            inputType = InputType.TYPE_CLASS_NUMBER
            hint = "daqiqa (1-600)"
        }
        AlertDialog.Builder(this)
            .setTitle("Necha daqiqa?")
            .setView(et)
            .setPositiveButton("OK") { _, _ ->
                try {
                    val m = et.text.toString().trim().toInt()
                    if (m in 1..600) choose(m * 60000L)
                } catch (_: Exception) {
                }
            }
            .setNegativeButton("Bekor", null)
            .show()
    }

    private fun choose(ms: Long) {
        Sess.start(this, pkg, ms)
        if (launch) {
            try {
                packageManager.getLaunchIntentForPackage(pkg)?.let {
                    startActivity(it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                }
            } catch (_: Exception) {
            }
        }
        finish()
    }

    private fun exit(blockMs: Long) {
        if (blockMs > 0 && pkg.isNotEmpty()) Sess.blockFor(this, pkg, blockMs)
        Sess.endSession(this)
        val hm = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(hm)
        finish()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        exit(0)
    }
}
