package uz.sanalar.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.os.Bundle
import android.util.Base64
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar
import kotlin.math.ceil

class TrackerWidget : AppWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) {
        for (id in ids) m.updateAppWidget(id, build(c, m, id))
        schedule(c)
        TimelineWidget.schedule(c)
    }

    override fun onAppWidgetOptionsChanged(c: Context, m: AppWidgetManager, id: Int, opts: Bundle) {
        m.updateAppWidget(id, build(c, m, id))
    }

    companion object {
        private val LINES = intArrayOf(R.id.l1, R.id.l2, R.id.l3, R.id.l4, R.id.l5, R.id.l6)
        // [soat sp, salavot sp, vazifa sp, 3-qator (0/1), chekka dp]
        private val LV = arrayOf(
            intArrayOf(44, 12, 17, 1, 10),
            intArrayOf(40, 11, 16, 1, 9),
            intArrayOf(36, 11, 16, 1, 8),
            intArrayOf(32, 10, 15, 1, 8),
            intArrayOf(28, 10, 15, 0, 6),
            intArrayOf(24, 9, 14, 0, 5),
            intArrayOf(22, 9, 13, 0, 4),
            intArrayOf(20, 8, 12, 0, 3),
            intArrayOf(16, 8, 11, 0, 3)
        )
        private const val SAL_FULL = "Alloohumma solli 'alaa Muhammadin va a'laa aali Muhammad"

        @JvmStatic
        fun updateAll(c: Context) {
            try {
                val m = AppWidgetManager.getInstance(c)
                val ids = m.getAppWidgetIds(ComponentName(c, TrackerWidget::class.java))
                for (id in ids) m.updateAppWidget(id, build(c, m, id))
            } catch (_e: Exception) { Store.log(_e) }
        }

        @JvmStatic
        fun schedule(c: Context) {
            try {
                val x = Calendar.getInstance().apply {
                    add(Calendar.DAY_OF_YEAR, 1)
                    set(Calendar.HOUR_OF_DAY, 0)
                    set(Calendar.MINUTE, 1)
                    set(Calendar.SECOND, 0)
                }
                val i = Intent(c, TrackerWidget::class.java).setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
                val m = AppWidgetManager.getInstance(c)
                i.putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, m.getAppWidgetIds(ComponentName(c, TrackerWidget::class.java)))
                val pi = PendingIntent.getBroadcast(c, 9, i, Store.flags())
                Store.am(c).set(AlarmManager.RTC, x.timeInMillis, pi)
            } catch (_e: Exception) { Store.log(_e) }
        }

        @JvmStatic
        fun roundedBg(c: Context, data: String, wdp: Int, hdp: Int, dim: Int): Bitmap? {
            return try {
                val b = Base64.decode(data.substring(data.indexOf(',') + 1), Base64.DEFAULT)
                // Avval o'lchami o'qiladi, katta rasm kichraytirib ochiladi (xotira tejaladi).
                val opt = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeByteArray(b, 0, b.size, opt)
                var sample = 1
                while (maxOf(opt.outWidth, opt.outHeight) / (sample * 2) >= 1120) sample *= 2
                opt.inJustDecodeBounds = false
                opt.inSampleSize = sample
                val src = BitmapFactory.decodeByteArray(b, 0, b.size, opt) ?: return null
                val d = c.resources.displayMetrics.density
                val w = maxOf(100f, wdp * d)
                val h = maxOf(60f, hdp * d)
                val k = minOf(1f, 560f / maxOf(w, h))
                val tw = maxOf(1, (w * k).toInt())
                val th = maxOf(1, (h * k).toInt())
                val sr = src.width.toFloat() / src.height
                val tr = tw.toFloat() / th
                var cw = src.width
                var ch = src.height
                if (sr > tr) cw = (ch * tr).toInt() else ch = (cw / tr).toInt()
                val x = (src.width - cw) / 2
                val y = (src.height - ch) / 2
                val crop = Bitmap.createBitmap(src, x, y, maxOf(1, cw), maxOf(1, ch))
                val scaled = Bitmap.createScaledBitmap(crop, tw, th, true)
                val out = Bitmap.createBitmap(tw, th, Bitmap.Config.ARGB_8888)
                val cv = Canvas(out)
                val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    shader = BitmapShader(scaled, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP)
                }
                val r = 20f * d * k
                val rf = RectF(0f, 0f, tw.toFloat(), th.toFloat())
                cv.drawRoundRect(rf, r, r, p)
                if (dim > 0) {
                    val p2 = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                        color = Color.argb(minOf(255, dim * 255 / 100), 0, 0, 0)
                    }
                    cv.drawRoundRect(rf, r, r, p2)
                }
                out
            } catch (_: Throwable) {
                null
            }
        }

        @JvmStatic
        fun build(c: Context, m: AppWidgetManager, id: Int): RemoteViews {
            var wdp = 250
            var hdp = 120
            try {
                val o = m.getAppWidgetOptions(id)
                val land = c.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
                wdp = o.getInt(if (land) AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH else AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, wdp)
                hdp = o.getInt(if (land) AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, hdp)
            } catch (_e: Exception) { Store.log(_e) }
            val rv = RemoteViews(c.packageName, if (wdp < 330) R.layout.widget_tracker_narrow else R.layout.widget_tracker)
            var title = "Madeena"
            var theme = "dark"
            var bgData = ""
            var dim = 0
            try {
                val s = Store.p(c).getString(Store.WID, "") ?: ""
                if (s.isNotEmpty()) {
                    val o = JSONObject(s)
                    title = o.optString("title", title)
                    theme = o.optString("theme", theme)
                    bgData = o.optString("bg", "")
                    dim = o.optInt("dim", 0)
                }
            } catch (_e: Exception) { Store.log(_e) }
            val bg = when (theme) {
                "light" -> R.drawable.widget_bg_light
                "glass" -> R.drawable.widget_bg_glass
                else -> R.drawable.widget_bg_dark
            }
            val bmp = if (bgData.isNotEmpty()) roundedBg(c, bgData, wdp, hdp, dim) else null
            if (bmp != null) {
                rv.setImageViewBitmap(R.id.wbg, bmp)
                rv.setViewVisibility(R.id.wbg, View.VISIBLE)
                rv.setInt(R.id.wroot, "setBackgroundColor", Color.TRANSPARENT)
            } else {
                rv.setViewVisibility(R.id.wbg, View.GONE)
                rv.setInt(R.id.wroot, "setBackgroundResource", bg)
            }
            rv.setTextViewText(R.id.wtitle, "Madeena")
            rv.setViewVisibility(R.id.wtitle, View.GONE)
            rv.setViewVisibility(R.id.wbg, View.GONE)
            rv.setInt(R.id.wroot, "setBackgroundResource", R.drawable.widget_bg_dark)

            val cu = TimelineWidget.current(c, TimelineWidget.snap(c))
            val txts = arrayOf(TimelineWidget.secLabel(TimelineWidget.snap(c), cu, false), cu.text, cu.sub)
            if (txts[0] == txts[1]) txts[0] = ""
            for (i in LINES.indices) {
                val txt = if (i < txts.size) txts[i] else ""
                if (txt.isNotEmpty()) {
                    rv.setTextViewText(LINES[i], txt)
                    rv.setViewVisibility(LINES[i], View.VISIBLE)
                } else {
                    rv.setViewVisibility(LINES[i], View.GONE)
                }
            }
            if (cu.key.isNotEmpty()) {
                rv.setViewVisibility(R.id.wck, View.VISIBLE)
                rv.setImageViewResource(R.id.wck, R.drawable.w_ck)
                val tg = Intent(c, TimelineWidget::class.java)
                    .setAction(TimelineWidget.ACT_TOGGLE)
                    .putExtra("k", cu.key)
                rv.setOnClickPendingIntent(R.id.wck, PendingIntent.getBroadcast(c, 35, tg, Store.flags()))
            } else if (cu.done) {
                rv.setViewVisibility(R.id.wck, View.VISIBLE)
                rv.setImageViewResource(R.id.wck, R.drawable.tl_ck_on)
            } else {
                rv.setViewVisibility(R.id.wck, View.GONE)
            }
            if (cu.skipKey.isNotEmpty()) {
                rv.setViewVisibility(R.id.wsk, View.VISIBLE)
                val sg = Intent(c, TimelineWidget::class.java)
                    .setAction(TimelineWidget.ACT_SKIP)
                    .putExtra("k", cu.skipKey)
                rv.setOnClickPendingIntent(R.id.wsk, PendingIntent.getBroadcast(c, 36, sg, Store.flags()))
            } else {
                rv.setViewVisibility(R.id.wsk, View.GONE)
            }
            applySize(c, rv, wdp, hdp, cu)
            return rv
        }

        /** Salavot HAR DOIM TO'LIQ ko'rinadi: qisqa shakl yo'q, razmerga qarab shrift kichrayadi va qatorlarga bo'linadi. */
        private fun applySize(c: Context, rv: RemoteViews, wdp0: Int, hdp0: Int, cu: TimelineWidget.Cur) {
            val wdp = maxOf(100, wdp0 - 8)
            val hdp = maxOf(80, hdp0 - 8)
            var pick = LV.size - 1
            var palines = 3
            search@ for (i in LV.indices) {
                val v = LV[i]
                val pad = v[4]
                val clock = v[0] * 1.15f + pad * 2
                val avail = maxOf(60f, wdp - pad * 2 - 16f - 3f)
                val tw = maxOf(60f, wdp - pad * 2 - 28f - 12f - 48f - (if (cu.skipKey.isNotEmpty()) 40f else 0f))
                val l2 = ceil(cu.text.length * 0.6f * v[2] / tw).toInt().coerceIn(1, 2)
                val card = 8f + 12f + 12 * 1.3f + l2 * v[2] * 1.3f + (if (v[3] == 1 && cu.sub.isNotEmpty()) 12 * 1.3f else 0f)
                val lines = ceil(SAL_FULL.length * 0.6f * v[1] / avail).toInt().coerceAtLeast(1)
                if (lines > 4) continue
                val pill = 15f + lines * v[1] * 1.3f + 10f
                if (clock + pill + card <= hdp) {
                    pick = i
                    palines = lines
                    break@search
                }
            }
            if (pick == LV.size - 1) {
                // Hech biri sig'masa ham salavot kesilmaydi: eng kichik shriftda kerakli qatorlar soni.
                val v = LV[pick]
                val avail = maxOf(60f, wdp - v[4] * 2 - 16f - 3f)
                palines = ceil(SAL_FULL.length * 0.6f * v[1] / avail).toInt().coerceIn(1, 6)
            }
            val v = LV[pick]
            val d = c.resources.displayMetrics.density
            rv.setTextViewTextSize(R.id.wclock, TypedValue.COMPLEX_UNIT_SP, v[0].toFloat())
            rv.setViewVisibility(R.id.wpill, View.VISIBLE)
            rv.setTextViewText(R.id.wpill, SAL_FULL)
            rv.setTextViewTextSize(R.id.wpill, TypedValue.COMPLEX_UNIT_SP, v[1].toFloat())
            rv.setInt(R.id.wpill, "setMaxLines", 7)
            val ph = ((if (pick <= 2) 8 else 6) * d).toInt()
            val pv = ((if (pick <= 2) 6 else 4) * d).toInt()
            rv.setViewPadding(R.id.wpill, ph, pv, ph, pv)
            rv.setTextViewTextSize(R.id.l2, TypedValue.COMPLEX_UNIT_SP, v[2].toFloat())
            if (v[3] == 0) rv.setViewVisibility(R.id.l3, View.GONE)
            val pad = (v[4] * d).toInt()
            rv.setViewPadding(R.id.wbox, pad, pad, pad, pad)
        }
    }
}
