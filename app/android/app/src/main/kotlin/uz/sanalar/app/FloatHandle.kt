package uz.sanalar.app

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.view.MotionEvent
import android.view.View
import kotlin.math.abs

internal class FloatHandle(private val f: FloatBtn, c: Context) : View(c) {
    private val p = Paint(Paint.ANTI_ALIAS_FLAG)
    private val rf = RectF()
    private var dx = 0f
    private var dy = 0f
    private var sx = 0
    private var sy = 0
    private var moved = false
    private var va: ValueAnimator? = null
    private val idle = Runnable { animate().alpha(0.5f).setDuration(250).start() }

    fun wake() {
        removeCallbacks(idle)
        animate().cancel()
        alpha = 1f
        postDelayed(idle, 3000)
    }

    fun cancel() {
        removeCallbacks(idle)
        va?.cancel()
    }

    override fun onDraw(c: Canvas) {
        val w = width.toFloat()
        val h = height.toFloat()
        val r = f.dpf(16f)
        rf.set(f.dpf(0.5f), f.dpf(0.5f), w - f.dpf(0.5f), h - f.dpf(0.5f))
        p.style = Paint.Style.FILL
        p.color = f.cCard
        c.drawRoundRect(rf, r, r, p)
        p.style = Paint.Style.STROKE
        p.strokeWidth = f.dpf(1f)
        p.color = f.cBd
        c.drawRoundRect(rf, r, r, p)
        p.style = Paint.Style.FILL
        p.color = f.cAc
        c.drawCircle(w / 2f, h / 2f, f.dpf(16f), p)
        p.color = f.cCard
        c.drawCircle(w / 2f, h / 2f, f.dpf(10.5f), p)
    }

    override fun onTouchEvent(e: MotionEvent): Boolean {
        val lp = f.blp ?: return true
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                dx = e.rawX
                dy = e.rawY
                sx = lp.x
                sy = lp.y
                moved = false
                wake()
                return true
            }
            MotionEvent.ACTION_MOVE -> {
                val mx = e.rawX - dx
                val my = e.rawY - dy
                if (!moved && abs(mx) + abs(my) > f.dp(8f)) {
                    moved = true
                    removeCallbacks(idle)
                    scaleX = 1.06f
                    scaleY = 1.06f
                    alpha = 1f
                }
                if (moved) {
                    lp.x = (sx + mx).toInt().coerceIn(0, f.W - lp.width)
                    lp.y = (sy + my).toInt().coerceIn(0, f.H - lp.height)
                    f.upd()
                }
                return true
            }
            MotionEvent.ACTION_UP -> {
                scaleX = 1f
                scaleY = 1f
                if (moved) endDrag() else f.openPanel()
                wake()
                return true
            }
            MotionEvent.ACTION_CANCEL -> {
                scaleX = 1f
                scaleY = 1f
                if (moved) endDrag()
                wake()
                return true
            }
            else -> return true
        }
    }

    private fun endDrag() {
        val lp = f.blp ?: return
        val cx = lp.x + lp.width / 2
        val side = if (cx < f.W / 2) 0 else 1
        val yf = (lp.y / f.H.toFloat()).coerceIn(0f, 1f)
        Store.p(f.s).edit().putInt(FloatBtn.K_SIDE, side).putFloat(FloatBtn.K_Y, yf).apply()
        val tx = if (side == 0) f.dp(6f) else f.W - lp.width - f.dp(6f)
        va = ValueAnimator.ofInt(lp.x, tx).apply {
            duration = 160
            addUpdateListener { a ->
                if (f.btn == null) return@addUpdateListener
                lp.x = a.animatedValue as Int
                f.upd()
            }
            start()
        }
    }
}
