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
        setPadding(dp(24), dp(16), dp(10), dp(16))
        setOnClickListener {
            LockScreenActivity.expanded = true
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
        Gravity.CENTER_VERTICAL
    ).apply {
        leftMargin = dp(2)
        rightMargin = dp(2)
    }
    content.addView(card, lp)
}

internal fun LockScreenActivity.renderList(s: JSONObject?) {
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
                LockScreenActivity.setRow(v, peek)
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
