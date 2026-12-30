package uz.sanalar.app

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.FrameLayout
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar

object Live {
    const val ID = 7002
    const val CODE = 7772
    const val CFG = "live_cfg"

    @Volatile
    @JvmField
    var last: Notification? = null

    @JvmStatic
    fun save(c: Context, json: String?): String {
        Store.p(c).edit().putString(CFG, json ?: "{}").apply()
        val r = refresh(c)
        KeepService.ensure(c)
        LockService.resync(c)
        return r
    }

    @JvmStatic
    fun on(c: Context): Boolean {
        return try {
            val o = JSONObject(Store.p(c).getString(CFG, "{}") ?: "{}")
            val t = o.optJSONArray("times")
            o.optInt("on", 0) == 1 && t != null && t.length() > 0
        } catch (_: Exception) {
            false
        }
    }

    private fun chr(v: RemoteViews, id: Int, target: Long) {
        val base = SystemClock.elapsedRealtime() + (target - System.currentTimeMillis())
        v.setChronometer(id, base, null, true)
        if (Build.VERSION.SDK_INT >= 24) v.setChronometerCountDown(id, true)
    }

    private fun shortErr(e: Throwable): String {
        val s = e.javaClass.simpleName + if (e.message == null) "" else ": ${e.message}"
        return if (s.length > 90) s.substring(0, 90) else s
    }

    @Synchronized
    @JvmStatic
    fun refresh(c: Context): String {
        return try {
            val nm = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val am = Store.am(c)
            val `in` = Intent(c, NotifReceiver::class.java).apply { putExtra("live", true) }
            val pi = PendingIntent.getBroadcast(c, CODE, `in`, Store.flags())
            if (!on(c)) {
                last = null
                nm.cancel(ID)
                am.cancel(pi)
                return "off"
            }
            val cfg = JSONObject(Store.p(c).getString(CFG, "{}") ?: "{}")
            val base = cfg.optJSONArray("times") ?: return "off"
            val days = cfg.optJSONObject("days")
            val cur = System.currentTimeMillis()
            var nxt = -1
            var best = Long.MAX_VALUE
            var t: org.json.JSONArray = base
            // Bugundan 7 kun oldinga: har kunning o'z namoz vaqtlari (Dart hisobi) bo'yicha eng yaqin namoz tanlanadi.
            for (off in 0..7) {
                val day = Calendar.getInstance().apply { add(Calendar.DAY_OF_YEAR, off) }
                val key = String.format(
                    "%04d-%02d-%02d",
                    day.get(Calendar.YEAR), day.get(Calendar.MONTH) + 1, day.get(Calendar.DAY_OF_MONTH)
                )
                val list = days?.optJSONArray(key) ?: base
                for (i in 0 until list.length()) {
                    val a = list.getJSONObject(i).optString("t").split(":")
                    val x = (day.clone() as Calendar).apply {
                        set(Calendar.HOUR_OF_DAY, a[0].trim().toInt())
                        set(Calendar.MINUTE, a[1].trim().toInt())
                        set(Calendar.SECOND, 0)
                        set(Calendar.MILLISECOND, 0)
                    }
                    if (x.timeInMillis > cur && x.timeInMillis < best) {
                        best = x.timeInMillis
                        nxt = i
                        t = list
                    }
                }
                if (nxt >= 0) break
            }
            val n = t.length()
            if (nxt < 0) return "off"
            Store.setAt(am, best + 1000, pi)
            if (!Notif.canShow(c, "live")) return "noperm"

            val np = t.getJSONObject(nxt)
            val title = "${np.optString("n")} ${np.optString("t")}"
            Notif.channels(c)
            val b = Notif.builder(c, "live")
            Notif.brand(c, b)
                .setContentTitle(title)
                .setContentText("Keyingi namoz")
                .setContentIntent(
                    PendingIntent.getActivity(c, 2, Intent(c, MainActivity::class.java), Store.flags())
                )
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setWhen(best)
                .setCategory(Notification.CATEGORY_STATUS)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
            @Suppress("DEPRECATION")
            if (Build.VERSION.SDK_INT < 26) b.setPriority(Notification.PRIORITY_LOW)

            var status = "ok"
            var custom = false
            if (Build.VERSION.SDK_INT >= 24) {
                try {
                    val pk = c.packageName
                    val sm = RemoteViews(pk, R.layout.live_small)
                    sm.setTextViewText(R.id.ls_sub, "Keyingi namoz")
                    sm.setTextViewText(R.id.ls_title, title)
                    chr(sm, R.id.ls_chr, best)
                    val bg = RemoteViews(pk, R.layout.live_big)
                    bg.setTextViewText(R.id.lb_sub, "Namoz vaqtlari")
                    chr(bg, R.id.lb_chr, best)
                    val col = intArrayOf(R.id.lb_c0, R.id.lb_c1, R.id.lb_c2, R.id.lb_c3, R.id.lb_c4, R.id.lb_c5)
                    val nam = intArrayOf(R.id.lb_n0, R.id.lb_n1, R.id.lb_n2, R.id.lb_n3, R.id.lb_n4, R.id.lb_n5)
                    val tim = intArrayOf(R.id.lb_t0, R.id.lb_t1, R.id.lb_t2, R.id.lb_t3, R.id.lb_t4, R.id.lb_t5)
                    val und = intArrayOf(R.id.lb_u0, R.id.lb_u1, R.id.lb_u2, R.id.lb_u3, R.id.lb_u4, R.id.lb_u5)
                    for (i in 0 until 6) {
                        if (i >= n) {
                            bg.setViewVisibility(col[i], View.INVISIBLE)
                            continue
                        }
                        val p = t.getJSONObject(i)
                        bg.setTextViewText(nam[i], p.optString("n"))
                        bg.setTextViewText(tim[i], p.optString("t"))
                        if (i == nxt) {
                            bg.setTextColor(nam[i], Notif.COLOR)
                            bg.setInt(und[i], "setBackgroundColor", Notif.COLOR)
                            bg.setViewVisibility(und[i], View.VISIBLE)
                        }
                    }
                    sm.apply(c, FrameLayout(c))
                    bg.apply(c, FrameLayout(c))
                    b.setStyle(Notification.DecoratedCustomViewStyle())
                    b.setCustomContentView(sm)
                    b.setCustomBigContentView(bg)
                    b.setShowWhen(false)
                    custom = true
                } catch (e: Throwable) {
                    status = "fb:${shortErr(e)}"
                }
            }
            if (!custom) {
                val sb = StringBuilder()
                for (i in 0 until n) {
                    val p = t.getJSONObject(i)
                    if (i > 0) sb.append('\n')
                    sb.append(if (i == nxt) "\u203A " else "   ")
                        .append(p.optString("n"))
                        .append("  ")
                        .append(p.optString("t"))
                }
                b.setStyle(Notification.BigTextStyle().bigText(sb.toString()))
                b.setShowWhen(true)
                b.setUsesChronometer(true)
                if (Build.VERSION.SDK_INT >= 24) b.setChronometerCountDown(true)
            }
            val built = b.build()
            last = built
            nm.notify(ID, built)
            status
        } catch (e: Throwable) {
            "err:${shortErr(e)}"
        }
    }
}
