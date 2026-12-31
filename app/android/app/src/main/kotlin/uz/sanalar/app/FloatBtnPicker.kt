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

internal fun FloatBtn.loadApps(): List<Array<Any?>> {
    val now = System.currentTimeMillis()
    FloatBtn.appCache?.let { if (now - FloatBtn.appCacheAt < 120000) return it }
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
    FloatBtn.appCache = out
    FloatBtn.appCacheAt = System.currentTimeMillis()
    return out
}

internal fun FloatBtn.warmApps() {
    if (FloatBtn.appLoading) return
    FloatBtn.appCache?.let { if (System.currentTimeMillis() - FloatBtn.appCacheAt < 120000) return }
    FloatBtn.appLoading = true
    Thread {
        try { loadApps() } catch (_e: Throwable) { Store.log(_e) }
        FloatBtn.appLoading = false
    }.start()
}

internal fun FloatBtn.fillPick() {
    if (panel == null) return
    picking = true
    val c = FloatBtn.appCache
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

internal fun FloatBtn.removeFav(pk: String) {
    try {
        val p = Store.p(s)
        val fav = JSONArray(p.getString(FloatBtn.K_FAV, "[]") ?: "[]")
        val out = JSONArray()
        for (i in 0 until fav.length()) {
            val o = fav.optJSONObject(i)
            if (o != null && pk == o.optString("p", "")) continue
            out.put(o)
        }
        p.edit().putString(FloatBtn.K_FAV, out.toString()).putBoolean(FloatBtn.K_INIT, true).apply()
    } catch (_e: Throwable) { Store.log(_e) }
}

internal fun FloatBtn.addFav(pk: String, nm: String) {
    try {
        val p = Store.p(s)
        val fav = try {
            JSONArray(p.getString(FloatBtn.K_FAV, "[]") ?: "[]")
        } catch (_: Exception) {
            JSONArray()
        }
        for (i in 0 until fav.length()) {
            val o = fav.optJSONObject(i)
            if (o != null && pk == o.optString("p", "")) return
        }
        fav.put(JSONObject().put("p", pk).put("n", nm))
        p.edit().putString(FloatBtn.K_FAV, fav.toString()).putBoolean(FloatBtn.K_INIT, true).apply()
    } catch (_e: Throwable) { Store.log(_e) }
}

internal fun FloatBtn.buildPick(items: List<Array<Any?>>?) {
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
    val back = FloatIcon(this@buildPick, s, FloatBtn.BACK).apply {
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
        val fav = JSONArray(Store.p(s).getString(FloatBtn.K_FAV, "[]") ?: "[]")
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
            val ic = if (d != null) FloatIcon(this@buildPick, s, d) else FloatIcon(this@buildPick, s, FloatBtn.APPS)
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
