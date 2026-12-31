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

internal fun FloatBtn.fill(apps: Boolean) {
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
        val back = FloatIcon(this@fill, s, FloatBtn.BACK).apply {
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
            val fav = JSONArray(Store.p(s).getString(FloatBtn.K_FAV, "[]") ?: "[]")
            for (i in 0 until fav.length()) {
                val o = fav.optJSONObject(i) ?: continue
                val pk = o.optString("p", "")
                if (pk.isEmpty() || pm.getLaunchIntentForPackage(pk) == null) continue
                val d = try { pm.getApplicationIcon(pk) } catch (_: Throwable) { null }
                val ic = if (d != null) FloatIcon(this@fill, s, d) else FloatIcon(this@fill, s, FloatBtn.APPS)
                cells.add(tile("pkg:$pk", o.optString("n", pk), ic, false))
            }
        } catch (_e: Throwable) { Store.log(_e) }
        cells.add(tile("pick", "Qo\u2019shish", FloatIcon(this@fill, s, FloatBtn.PLUS), false))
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
                val kd = when (k) { "ph" -> FloatBtn.PHONE; "sm" -> FloatBtn.SMS; else -> FloatBtn.CAM }
                cells.add(tile(k, x[1], FloatIcon(this@fill, s, kd), false))
            } else {
                val kind = when (k) { "hm" -> FloatBtn.HOME; "tl" -> FloatBtn.TL; "nt" -> FloatBtn.NOTE; else -> FloatBtn.APPS }
                cells.add(tile(k, x[1], FloatIcon(this@fill, s, kind), false))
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
