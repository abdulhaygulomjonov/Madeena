package uz.sanalar.app

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.view.Gravity
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import org.json.JSONObject

class BlockActivity : Activity() {
    companion object {
        @Volatile
        @JvmField
        var UP = false
    }

    override fun onResume() {
        super.onResume()
        UP = true
    }

    override fun onPause() {
        UP = false
        super.onPause()
    }

    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        var t = "Bu ilova bloklangan"
        var sub = "Hozir bu ilovadan foydalana olmaysiz"
        var btn = "Bosh ekranga"
        try {
            val o = JSONObject(Blk.p(this).getString("blk_txt", "{}") ?: "{}")
            t = o.optString("t", t)
            sub = o.optString("s", sub)
            btn = o.optString("b", btn)
        } catch (_: Exception) {
        }
        if (intent.getBooleanExtra("lim", false)) {
            t = "Kunlik limit tugadi"
            try {
                t = JSONObject(Blk.p(this).getString("blk_txt", "{}") ?: "{}").optString("lt", t)
            } catch (_: Exception) {
            }
        }
        if (intent.getBooleanExtra("nsfw", false)) {
            t = "Nomaqbul kontent to'xtatildi"
            sub = "Filtr bu qidiruv yoki sahifani yopdi"
            try {
                val o = JSONObject(Blk.p(this).getString("blk_txt", "{}") ?: "{}")
                t = o.optString("nt", t)
                sub = o.optString("ns", sub)
            } catch (_: Exception) {
            }
        }
        val until = intent.getLongExtra("until", 0)
        if (until > 0 && until != Long.MAX_VALUE) {
            val m = maxOf(1L, (until - System.currentTimeMillis() + 59999) / 60000)
            sub = if (m >= 60) "Yana ${m / 60} soat ${m % 60} daqiqa bloklangan" else "Yana $m daqiqa bloklangan"
        } else if (until == Long.MAX_VALUE) {
            sub = "Bu ilova butunlay bloklangan"
        }
        val site = intent.getStringExtra("site")
        if (site != null) t = "Bu sayt bloklangan"
        var name = site ?: ""
        try {
            val pk = intent.getStringExtra("pkg")
            if (pk != null) {
                val pm = packageManager
                name = pm.getApplicationInfo(pk, 0).loadLabel(pm).toString()
            }
        } catch (_: Exception) {
        }
        val d = resources.displayMetrics.density
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding((28 * d).toInt(), (28 * d).toInt(), (28 * d).toInt(), (28 * d).toInt())
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(Color.parseColor("#0C121E"), Color.parseColor("#34404C"))
            )
        }
        val ic = TextView(this).apply {
            text = "⛔"
            textSize = 54f
            gravity = Gravity.CENTER
        }
        val tt = TextView(this).apply {
            text = t
            setTextColor(Color.parseColor("#FFF8EE"))
            textSize = 24f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(0, (14 * d).toInt(), 0, (6 * d).toInt())
        }
        val nm = TextView(this).apply {
            text = name
            setTextColor(Color.parseColor("#F1DFCB"))
            textSize = 18f
            gravity = Gravity.CENTER
        }
        val sb = TextView(this).apply {
            text = sub
            setTextColor(Color.parseColor("#B1977E"))
            textSize = 15f
            gravity = Gravity.CENTER
            setPadding(0, (8 * d).toInt(), 0, (28 * d).toInt())
        }
        val bt = Button(this).apply {
            text = btn
            isAllCaps = false
            setTextColor(Color.parseColor("#FFF8EE"))
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#7B482B"))
                cornerRadius = 28 * d
            }
            setPadding((36 * d).toInt(), (12 * d).toInt(), (36 * d).toInt(), (12 * d).toInt())
            setOnClickListener { home() }
        }
        root.addView(ic)
        root.addView(tt)
        root.addView(nm)
        root.addView(sb)
        root.addView(bt)
        setContentView(root)
    }

    private fun home() {
        val h = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(h)
        finish()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        home()
    }

    override fun onNewIntent(i: Intent) {
        super.onNewIntent(i)
        setIntent(i)
        recreate()
    }
}
