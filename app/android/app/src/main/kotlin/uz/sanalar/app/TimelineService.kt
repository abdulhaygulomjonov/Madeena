package uz.sanalar.app

import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.BackgroundColorSpan
import android.text.style.ForegroundColorSpan
import android.text.style.RelativeSizeSpan
import android.text.style.StrikethroughSpan
import android.text.style.StyleSpan
import android.text.style.UnderlineSpan
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import java.util.Calendar

class TimelineService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory = Fac(applicationContext)

    companion object {
        @JvmStatic
        fun short(t: String, max: Int = 60): String {
            // Uzun nom kartani cho'zib yubormasin (vaqt qatori saqlanib qoladi).
            val one = t.replace('\n', ' ').trim()
            return if (one.length <= max) one else one.take(max).trimEnd() + "…"
        }

        @JvmStatic
        fun applyStyle(sb: SpannableStringBuilder, st: String?, done: Boolean) {
            if (st.isNullOrEmpty() || sb.isEmpty()) return
            val p = st.split(";")
            val fl = if (p.isNotEmpty()) p[0] else ""
            val col = if (p.size > 1) p[1] else ""
            val hl = if (p.size > 3) p[3] else ""
            val n = sb.length
            val f = Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
            val b = fl.contains('b')
            val i = fl.contains('i')
            if (b && i) sb.setSpan(StyleSpan(Typeface.BOLD_ITALIC), 0, n, f)
            else if (b) sb.setSpan(StyleSpan(Typeface.BOLD), 0, n, f)
            else if (i) sb.setSpan(StyleSpan(Typeface.ITALIC), 0, n, f)
            if (fl.contains('u')) sb.setSpan(UnderlineSpan(), 0, n, f)
            if (fl.contains('s')) sb.setSpan(StrikethroughSpan(), 0, n, f)
            try {
                if (hl.length == 7) {
                    sb.setSpan(BackgroundColorSpan(Color.parseColor(hl)), 0, n, f)
                    sb.setSpan(ForegroundColorSpan(Color.parseColor("#14181F")), 0, n, f)
                }
            } catch (_e: Exception) { Store.log(_e) }
            try {
                if (col.length == 7 && !done && hl.length != 7) {
                    sb.setSpan(ForegroundColorSpan(Color.parseColor(col)), 0, n, f)
                }
            } catch (_e: Exception) { Store.log(_e) }
            val z = try {
                if (p.size > 2 && p[2].isNotEmpty()) p[2].toInt() else 0
            } catch (_: Exception) {
                0
            }
            when (z) {
                -1 -> sb.setSpan(RelativeSizeSpan(0.85f), 0, n, f)
                1 -> sb.setSpan(RelativeSizeSpan(1.2f), 0, n, f)
                2 -> sb.setSpan(RelativeSizeSpan(1.4f), 0, n, f)
            }
        }
    }

    class Row {
        var sec = false
        var done = false
        var cur = false
        var info = false
        var text = ""
        var sub = ""
        var key = ""
        var st = ""
    }

    class Fac(private val c: Context) : RemoteViewsFactory {
        private var rows: List<Row> = ArrayList()

        override fun onCreate() {}
        override fun onDestroy() {
            rows = emptyList()
        }

        override fun onDataSetChanged() {
            val out = ArrayList<Row>()
            try {
                val s = TimelineWidget.snap(c)
                if (s == null) {
                    rows = out
                    return
                }
                if (!TimelineWidget.fresh(s)) {
                    out.add(Row().apply {
                        info = true
                        text = "Yangi kun boshlandi. Timeline yangilanishi uchun ilovani oching."
                    })
                    rows = out
                    return
                }
                val a = s.optJSONArray("rows")
                val pick = TimelineWidget.current(c, s).key
                val n = Calendar.getInstance()
                val nm = n.get(Calendar.HOUR_OF_DAY) * 60 + n.get(Calendar.MINUTE)
                var curSec = -1
                var anyM = false
                if (a != null) {
                    for (i in 0 until a.length()) {
                        val o = a.getJSONObject(i)
                        if ("s" == o.optString("ty") && o.optInt("m", -1) >= 0) {
                            anyM = true
                            if (o.optInt("m") <= nm) curSec = i
                        }
                    }
                    for (i in 0 until a.length()) {
                        val o = a.getJSONObject(i)
                        val r = Row().apply {
                            sec = "s" == o.optString("ty")
                            text = o.optString("t")
                            sub = o.optString("u")
                            key = o.optString("k")
                            st = o.optString("s")
                            done = o.optInt("x", 0) == 1
                            cur = o.optInt("c", 0) == 1
                        }
                        if (r.sec && anyM) r.cur = (i == curSec)
                        if (pick.isNotEmpty()) r.cur = (r.key == pick)
                        out.add(r)
                    }
                }
            } catch (_e: Exception) { Store.log(_e) }
            rows = out
        }

        override fun getCount(): Int = rows.size

        @Suppress("DEPRECATION")
        override fun getViewAt(pos: Int): RemoteViews? {
            if (pos < 0 || pos >= rows.size) return null
            val r = rows[pos]
            val pk = c.packageName
            val v = RemoteViews(pk, if (r.sec) R.layout.tl_item_sec else R.layout.tl_item_task)
            val txt: CharSequence = if (r.sec) {
                if (r.sub.isNotEmpty()) {
                    val sb2 = SpannableStringBuilder(r.text)
                    val a2 = sb2.length + 1
                    sb2.append("\n").append(r.sub)
                    sb2.setSpan(RelativeSizeSpan(0.7f), a2, sb2.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                    sb2.setSpan(StyleSpan(Typeface.NORMAL), a2, sb2.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                    sb2
                } else r.text
            } else {
                val sb = SpannableStringBuilder(short(r.text))
                applyStyle(sb, r.st, r.done)
                if (r.sub.isNotEmpty()) {
                    val a = sb.length + 1
                    sb.append("\n").append(r.sub)
                    sb.setSpan(RelativeSizeSpan(0.8f), a, sb.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                }
                sb
            }
            v.setTextViewText(R.id.tl_name, txt)
            v.setTextColor(R.id.tl_name, c.resources.getColor(if (r.done) R.color.tl_mu else R.color.tl_tx))
            val hot = r.cur && !r.done
            v.setInt(
                R.id.tl_card,
                "setBackgroundResource",
                if (r.sec) (if (hot) R.drawable.tl_sec_cur else R.drawable.tl_sec)
                else (if (hot) R.drawable.tl_card_cur else R.drawable.tl_card)
            )
            if (r.info || r.key.isEmpty()) {
                v.setViewVisibility(R.id.tl_ck, View.GONE)
            } else {
                v.setViewVisibility(R.id.tl_ck, View.VISIBLE)
                v.setImageViewResource(R.id.tl_ck, if (r.done) R.drawable.tl_ck_on else R.drawable.tl_ck_off)
                val f = Intent().putExtra("k", r.key)
                v.setOnClickFillInIntent(R.id.tl_ck, f)
            }
            return v
        }

        override fun getLoadingView(): RemoteViews? = null
        override fun getViewTypeCount(): Int = 2
        override fun getItemId(pos: Int): Long = pos.toLong()
        override fun hasStableIds(): Boolean = true
    }
}
