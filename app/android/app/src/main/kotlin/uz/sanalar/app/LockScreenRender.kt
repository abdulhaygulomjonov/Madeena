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

internal fun LockScreenActivity.renderOne(s: JSONObject?) {
    val cu = TimelineWidget.current(this, s)
    val card = LinearLayout(this).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
        setBackgroundResource(R.drawable.tl_card_cur)
        setPadding(dp(18), dp(14), dp(6), dp(14))
        setOnClickListener {
            LockScreenActivity.expanded = true
            render()
        }
    }
    val colLayout = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        gravity = Gravity.CENTER_VERTICAL
    }
    val secText = TimelineWidget.secLabel(s, cu, true)
    if (secText.isNotEmpty()) {
        colLayout.addView(TextView(this).apply {
            text = secText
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
        textSize = 21f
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
            setTextColor(col(R.color.tl_mu))
            textSize = 15f
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, dp(8), dp(20), dp(8))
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
                    LockScreenActivity.expanded = true
                    render()
                }
            }
        }
        card.addView(ck, LinearLayout.LayoutParams(dp(76), dp(76)))
    }
    val lp = FrameLayout.LayoutParams(
        FrameLayout.LayoutParams.MATCH_PARENT,
        FrameLayout.LayoutParams.WRAP_CONTENT,
        Gravity.TOP
    )
    content.addView(card, lp)
}

internal fun LockScreenActivity.renderList(s: JSONObject?) {
    val sv = ScrollView(this).apply { isVerticalScrollBarEnabled = false }
    val list = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
    sv.addView(list)
    content.addView(sv, FrameLayout.LayoutParams(-1, -1))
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
    var focus: View? = null
    try {
        for (i in 0 until a.length()) {
            val o = a.getJSONObject(i)
            val sec = "s" == o.optString("ty")
            val key = o.optString("k")
            val done = o.optInt("x", 0) == 1
            val cur = key.isNotEmpty() && key == pick
            val row = LinearLayout(this).apply { gravity = Gravity.CENTER_VERTICAL }
            // Chap tomondagi vertikal chiziq va nuqta.
            val rail = FrameLayout(this)
            rail.addView(View(this).apply { setBackgroundColor(col(R.color.tl_line)) },
                FrameLayout.LayoutParams(dp(2), -1, Gravity.CENTER_HORIZONTAL))
            val size = dp(if (sec) 14 else 9)
            rail.addView(View(this).apply {
                background = GradientDrawable().apply {
                    shape = GradientDrawable.OVAL
                    setColor(col(if (cur || done) R.color.tl_ac else if (sec) R.color.tl_gold else R.color.tl_stroke))
                }
            }, FrameLayout.LayoutParams(size, size, Gravity.CENTER))
            row.addView(rail, LinearLayout.LayoutParams(dp(20), -1))
            val body = LinearLayout(this).apply {
                gravity = Gravity.CENTER_VERTICAL
                minimumHeight = dp(48)
                setPadding(dp(14), dp(4), 0, dp(4))
                if (cur && !done) setBackgroundResource(R.drawable.tl_card)
            }
            val sub = o.optString("u")
            val sb = SpannableStringBuilder(if (sec) o.optString("t") else TimelineService.short(o.optString("t")))
            if (!sec) TimelineService.applyStyle(sb, o.optString("s"), done)
            if (sub.isNotEmpty()) sb.append(" · ").append(sub)
            body.addView(TextView(this).apply {
                text = sb
                textSize = if (sec) 17f else 16f
                if (sec) setTypeface(null, Typeface.BOLD)
                setTextColor(col(if (cur && sec) R.color.tl_ac else if (sec) R.color.tl_gold else if (done) R.color.tl_mu else R.color.tl_tx))
            }, LinearLayout.LayoutParams(0, -2, 1f))
            if (key.isNotEmpty()) {
                body.addView(ImageView(this).apply {
                    setImageResource(if (done) R.drawable.tl_ck_on else R.drawable.tl_ck_off)
                    setPadding(dp(10), dp(10), dp(10), dp(10))
                    setOnClickListener { tick(key) }
                }, LinearLayout.LayoutParams(dp(46), dp(46)))
            }
            row.addView(body, LinearLayout.LayoutParams(0, -2, 1f).apply { leftMargin = dp(8) })
            if (cur) focus = row
            list.addView(row, LinearLayout.LayoutParams(-1, -2))
        }
        lastSv = sv
        val y = keepY
        val f = focus
        sv.viewTreeObserver.addOnPreDrawListener(object : ViewTreeObserver.OnPreDrawListener {
            override fun onPreDraw(): Boolean {
                sv.viewTreeObserver.removeOnPreDrawListener(this)
                if (y >= 0) sv.scrollTo(0, y)
                else if (f != null) sv.scrollTo(0, maxOf(0, f.top - sv.height / 3))
                return true
            }
        })
    } catch (_e: Throwable) { Store.log(_e) }
}
