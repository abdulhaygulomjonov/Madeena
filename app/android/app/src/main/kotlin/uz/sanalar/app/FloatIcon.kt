package uz.sanalar.app

import android.content.Context
import android.graphics.Canvas
import android.graphics.DashPathEffect
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.drawable.Drawable
import android.view.View
import uz.sanalar.app.FloatBtn.Companion.APP
import uz.sanalar.app.FloatBtn.Companion.APPS
import uz.sanalar.app.FloatBtn.Companion.BACK
import uz.sanalar.app.FloatBtn.Companion.CAM
import uz.sanalar.app.FloatBtn.Companion.HOME
import uz.sanalar.app.FloatBtn.Companion.NOTE
import uz.sanalar.app.FloatBtn.Companion.PHONE
import uz.sanalar.app.FloatBtn.Companion.PLUS
import uz.sanalar.app.FloatBtn.Companion.SMS
import uz.sanalar.app.FloatBtn.Companion.TL

internal class FloatIcon : View {
    private val f: FloatBtn
    private val kind: Int
    private val dr: Drawable?
    private val p = Paint(Paint.ANTI_ALIAS_FLAG)

    constructor(f: FloatBtn, c: Context, kind: Int) : super(c) {
        this.f = f
        this.kind = kind
        this.dr = null
    }

    constructor(f: FloatBtn, c: Context, d: Drawable) : super(c) {
        this.f = f
        this.kind = APP
        this.dr = d
    }

    override fun onDraw(c: Canvas) {
        val w = width.toFloat()
        val h = height.toFloat()
        val sz = minOf(w, h)
        val cx = w / 2f
        val cy = h / 2f
        if (kind == APP && dr != null) {
            val r = sz * 0.5f
            c.save()
            val cl = Path().apply {
                addRoundRect(RectF(cx - r, cy - r, cx + r, cy + r), sz * 0.24f, sz * 0.24f, Path.Direction.CW)
            }
            c.clipPath(cl)
            dr.setBounds((cx - r).toInt(), (cy - r).toInt(), (cx + r).toInt(), (cy + r).toInt())
            dr.draw(c)
            c.restore()
            return
        }
        if (kind != BACK) {
            p.style = Paint.Style.STROKE
            p.strokeWidth = f.dpf(if (kind == PLUS) 1.5f else 1f)
            p.color = (f.cMu and 0x00FFFFFF) or 0x99000000.toInt()
            p.pathEffect = if (kind == PLUS) DashPathEffect(floatArrayOf(f.dpf(4f), f.dpf(3f)), 0f) else null
            c.drawCircle(cx, cy, sz / 2f - f.dpf(1f), p)
            p.pathEffect = null
        }
        c.save()
        val sc = sz * (if (kind == BACK) 0.62f else 0.46f) / 24f
        c.translate(cx, cy)
        c.scale(sc, sc)
        c.translate(-12f, -12f)
        p.style = Paint.Style.STROKE
        p.strokeWidth = if (kind == BACK) 2f else 1.8f
        p.strokeCap = Paint.Cap.ROUND
        p.strokeJoin = Paint.Join.ROUND
        p.color = if (kind == PLUS) f.cMu else f.cAc
        val g = Path()
        when (kind) {
            HOME -> {
                g.moveTo(4f, 11f); g.lineTo(12f, 4f); g.lineTo(20f, 11f)
                g.lineTo(20f, 20f); g.lineTo(15f, 20f); g.lineTo(15f, 14f)
                g.lineTo(9f, 14f); g.lineTo(9f, 20f); g.lineTo(4f, 20f); g.close()
            }
            TL -> {
                g.addRoundRect(RectF(3.5f, 5f, 20.5f, 20f), 3f, 3f, Path.Direction.CW)
                g.moveTo(3.5f, 10f); g.lineTo(20.5f, 10f)
                g.moveTo(8f, 3f); g.lineTo(8f, 7f)
                g.moveTo(16f, 3f); g.lineTo(16f, 7f)
                g.moveTo(8f, 14f); g.lineTo(12f, 14f)
            }
            APPS -> {
                g.addRoundRect(RectF(4f, 4f, 10.5f, 10.5f), 1.5f, 1.5f, Path.Direction.CW)
                g.addRoundRect(RectF(13.5f, 4f, 20f, 10.5f), 1.5f, 1.5f, Path.Direction.CW)
                g.addRoundRect(RectF(4f, 13.5f, 10.5f, 20f), 1.5f, 1.5f, Path.Direction.CW)
                g.addRoundRect(RectF(13.5f, 13.5f, 20f, 20f), 1.5f, 1.5f, Path.Direction.CW)
            }
            PLUS -> {
                g.moveTo(12f, 6f); g.lineTo(12f, 18f)
                g.moveTo(6f, 12f); g.lineTo(18f, 12f)
            }
            PHONE -> {
                g.moveTo(5f, 4f); g.lineTo(9f, 4f); g.lineTo(10.5f, 8.5f); g.lineTo(8.5f, 10f)
                g.cubicTo(9.5f, 12.5f, 11.5f, 14.5f, 14f, 15.5f)
                g.lineTo(15.5f, 13.5f); g.lineTo(20f, 15f); g.lineTo(20f, 19f)
                g.cubicTo(11f, 20f, 4f, 13f, 5f, 4f); g.close()
            }
            SMS -> {
                g.addRoundRect(RectF(4f, 5f, 20f, 16f), 3f, 3f, Path.Direction.CW)
                g.moveTo(9f, 16f); g.lineTo(9f, 20f); g.lineTo(13f, 16f)
            }
            NOTE -> {
                g.moveTo(17f, 11f); g.lineTo(17f, 6.5f)
                g.quadTo(17f, 4f, 14.5f, 4f); g.lineTo(6.5f, 4f)
                g.quadTo(4f, 4f, 4f, 6.5f); g.lineTo(4f, 17.5f)
                g.quadTo(4f, 20f, 6.5f, 20f); g.lineTo(10f, 20f)
                g.moveTo(8f, 9f); g.lineTo(13f, 9f)
                g.moveTo(8f, 12.5f); g.lineTo(11f, 12.5f)
                g.moveTo(19.5f, 9f); g.lineTo(21.2f, 10.7f); g.lineTo(14.2f, 17.7f)
                g.lineTo(11.5f, 18.5f); g.lineTo(12.3f, 15.8f); g.close()
                g.moveTo(17.8f, 10.7f); g.lineTo(19.5f, 12.4f)
            }
            CAM -> {
                g.addRoundRect(RectF(3.5f, 7f, 20.5f, 19f), 3f, 3f, Path.Direction.CW)
                g.moveTo(8.5f, 7f); g.lineTo(10f, 4.5f); g.lineTo(14f, 4.5f); g.lineTo(15.5f, 7f)
                g.addCircle(12f, 13f, 3.5f, Path.Direction.CW)
            }
            BACK -> {
                g.moveTo(19f, 12f); g.lineTo(5f, 12f)
                g.moveTo(11f, 6f); g.lineTo(5f, 12f); g.lineTo(11f, 18f)
            }
        }
        c.drawPath(g, p)
        c.restore()
    }

}
