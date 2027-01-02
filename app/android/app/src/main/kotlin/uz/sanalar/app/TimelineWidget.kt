package uz.sanalar.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

class TimelineWidget : AppWidgetProvider() {
    class Cur {
        @JvmField var sec = ""
        @JvmField var text = ""
        @JvmField var sub = ""
        @JvmField var key = ""
        @JvmField var done = false
        @JvmField var idx = 0
        @JvmField var skipKey = ""
    }

    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) {
        for (id in ids) m.updateAppWidget(id, build(c, id, false))
        try {
            m.notifyAppWidgetViewDataChanged(ids, R.id.tl_list)
        } catch (_e: Exception) { Store.log(_e) }
        schedule(c)
    }

    override fun onAppWidgetOptionsChanged(c: Context, m: AppWidgetManager, id: Int, o: Bundle) {
        m.updateAppWidget(id, build(c, id, false))
    }

    override fun onReceive(c: Context, i: Intent?) {
        val a = i?.action
        if (ACT_TOGGLE == a) {
            toggle(c, i.getStringExtra("k"))
            updateAll(c)
            MainActivity.emitGlobalEvent("hmWidApply", emptyMap())
            return
        }
        if (ACT_SKIP == a) {
            skip(c, i.getStringExtra("k"))
            updateAll(c)
            return
        }
        if (ACT_EXPAND == a) {
            setOpen(c, !isOpen(c))
            updateAll(c, true)
            return
        }
        if (ACT_REFRESH == a) {
            setOpen(c, false)
            updateAll(c, true)
            schedule(c)
            return
        }
        super.onReceive(c, i)
    }

    override fun onEnabled(c: Context) {
        schedule(c)
    }

    override fun onDisabled(c: Context) {
        schedule(c)
    }

    companion object {
        const val ACT_TOGGLE = "uz.madeena.TL_TOGGLE"
        const val ACT_REFRESH = "uz.madeena.TL_REFRESH"
        const val ACT_EXPAND = "uz.madeena.TL_EXPAND"
        const val ACT_SKIP = "uz.madeena.TL_SKIP"
        const val SKIPS = "tl_skips"
        const val SNAP = "tl_snap"
        const val QUEUE = "tl_queue"
        const val OPEN = "tl_open"

        @JvmStatic
        fun isOpen(c: Context): Boolean {
            return try {
                Store.p(c).getBoolean(OPEN, false)
            } catch (e: Exception) { Store.log(e); 
                false
            }
        }

        @JvmStatic
        fun setOpen(c: Context, v: Boolean) {
            try {
                Store.p(c).edit().putBoolean(OPEN, v).apply()
            } catch (_e: Exception) { Store.log(_e) }
        }

        /** Bugun o'tkazib yuborilgan vazifa kalitlari (kun almashganda avtomatik tozalanadi). */
        @JvmStatic
        fun skipped(c: Context): Set<String> {
            val out = HashSet<String>()
            try {
                val a = JSONArray(Store.p(c).getString(SKIPS, "[]") ?: "[]")
                out.addAll(Logic.skipsOf(List(a.length()) { a.optString(it) }, todayKey()))
            } catch (_e: Exception) { Store.log(_e) }
            return out
        }

        /** Hozirgi vazifani bajarilgan deb belgilamasdan keyingisiga o'tkazadi. */
        @Synchronized
        @JvmStatic
        fun skip(c: Context, key: String?) {
            if (key.isNullOrEmpty()) return
            try {
                val old = try {
                    JSONArray(Store.p(c).getString(SKIPS, "[]") ?: "[]")
                } catch (e: Exception) { Store.log(e); JSONArray()
                }
                val n = JSONArray()
                for (v in Logic.addSkip(List(old.length()) { old.optString(it) }, todayKey(), key)) n.put(v)
                Store.p(c).edit().putString(SKIPS, n.toString()).apply()
            } catch (_e: Exception) { Store.log(_e) }
        }

        @JvmStatic
        // Joriy vazifa bo'limi: "Shom · 17:10".
        fun secLabel(s: JSONObject?, cu: Cur, time: Boolean): String {
            val a = s?.optJSONArray("rows") ?: return cu.sec
            if (cu.key.isEmpty()) return cu.sec
            for (i in minOf(cu.idx, a.length() - 1) downTo 0) {
                val o = a.optJSONObject(i) ?: continue
                if (o.optString("ty") != "s") continue
                val u = o.optString("u")
                return o.optString("t") + if (time && u.isNotEmpty()) " · $u" else ""
            }
            return cu.sec
        }

        fun current(c: Context, s: JSONObject?): Cur {
            val sk = skipped(c)
            val r = Cur()
            if (s == null) {
                r.text = "Timeline bo’sh. Ilovani bir marta oching."
                return r
            }
            if (!fresh(s)) {
                r.text = "Yangi kun boshlandi. Yangilash uchun ilovani oching."
                return r
            }
            val a = s.optJSONArray("rows")
            if (a == null || a.length() == 0) {
                r.text = "Bugun uchun vazifa yo’q."
                return r
            }
            try {
                val n = Calendar.getInstance()
                val nm = n.get(Calendar.HOUR_OF_DAY) * 60 + n.get(Calendar.MINUTE)
                val section = Logic.currentSection(
                    List(a.length()) {
                        val o = a.getJSONObject(it)
                        Logic.Row("s" == o.optString("ty"), o.optInt("m", -1), o.optInt("c", 0) == 1, o.optString("t"))
                    },
                    nm,
                    sk
                )
                val curSec = section.index
                val anyM = section.timed
                val range = Rules.sectionRange(
                    List(a.length()) { "s" == a.getJSONObject(it).optString("ty") },
                    curSec,
                    anyM
                )
                val from = range.first
                val to = range.last + 1
                val secName = if (curSec >= 0) a.getJSONObject(curSec).optString("t") else (if (anyM) "Bomdoddan avval" else "")
                for (i in from until to) {
                    val o = a.getJSONObject(i)
                    if (o.optString("k").isNotEmpty() && o.optInt("x", 0) != 1 && !sk.contains(o.optString("k"))) {
                        val sec = "s" == o.optString("ty")
                        r.idx = i
                        r.key = o.optString("k")
                        r.sec = if (sec) "Namoz vaqti" else secName
                        r.text = o.optString("t")
                        r.sub = o.optString("u")
                        r.skipKey = r.key
                        return r
                    }
                }
                // Bo'limda umuman vazifa bo'lmasa — namoz nomi va vaqtini ko'rsatamiz.
                var hasTask = false
                for (i in from until to) {
                    if (a.getJSONObject(i).optString("k").isNotEmpty()) hasTask = true
                }
                val secTime = if (curSec >= 0) a.getJSONObject(curSec).optString("u") else ""
                if (!hasTask && secName.isNotEmpty() && secTime.isNotEmpty()) {
                    r.idx = maxOf(0, from)
                    r.sec = "Namoz vaqti"
                    r.text = secName
                    r.sub = secTime
                    r.skipKey = "s:$secName"
                    return r
                }
                r.idx = maxOf(0, from)
                r.sec = secName
                var anySk = false
                for (i in from until to) {
                    val o = a.getJSONObject(i)
                    if (o.optString("k").isNotEmpty() && o.optInt("x", 0) != 1 && sk.contains(o.optString("k"))) anySk = true
                }
                if (anySk && secName.isNotEmpty()) r.skipKey = "s:$secName"
                r.text = if (anySk) "Qolganlari o’tkazib yuborildi" else "Barchasi bajarildi"
                r.done = true
            } catch (e: Exception) { Store.log(e); 
                r.text = "Timeline"
            }
            return r
        }

        @Synchronized
        @JvmStatic
        fun save(c: Context, json: String?) {
            try {
                Store.p(c).edit().putString(SNAP, json ?: "").apply()
            } catch (_e: Exception) { Store.log(_e) }
            updateAll(c)
        }

        @Synchronized
        @JvmStatic
        fun snap(c: Context): JSONObject? {
            try {
                val s = Store.p(c).getString(SNAP, "") ?: ""
                if (s.isNotEmpty()) return roll(c, JSONObject(s))
            } catch (_e: Exception) { Store.log(_e) }
            return null
        }

        @JvmStatic
        fun roll(c: Context, o: JSONObject): JSONObject {
            try {
                val t = todayKey()
                if (t == o.optString("d")) return o
                val nx = o.optJSONObject("next") ?: return o
                val rows = nx.optJSONArray(t) ?: return o
                val n = JSONObject()
                n.put("d", t)
                n.put("rows", rows)
                val rest = JSONObject()
                val it = nx.keys()
                while (it.hasNext()) {
                    val k = it.next()
                    if (k > t) rest.put(k, nx.get(k))
                }
                n.put("next", rest)
                Store.p(c).edit().putString(SNAP, n.toString()).apply()
                return n
            } catch (e: Exception) { Store.log(e); 
                return o
            }
        }

        @Synchronized
        @JvmStatic
        fun drainQueue(c: Context): String {
            val q = Store.p(c).getString(QUEUE, "[]") ?: "[]"
            Store.p(c).edit().putString(QUEUE, "[]").apply()
            return q
        }

        @JvmStatic
        fun todayKey(): String {
            return Logic.dayKey(Calendar.getInstance())
        }

        @JvmStatic
        fun fresh(s: JSONObject?): Boolean = s != null && todayKey() == s.optString("d")

        @Synchronized
        @JvmStatic
        fun toggle(c: Context, key: String?) {
            if (key.isNullOrEmpty()) return
            try {
                val s = snap(c) ?: return
                if (!fresh(s)) return
                val rows = s.optJSONArray("rows") ?: return
                var hit = false
                for (i in 0 until rows.length()) {
                    val r = rows.getJSONObject(i)
                    if (key == r.optString("k")) {
                        r.put("x", if (r.optInt("x", 0) == 1) 0 else 1)
                        hit = true
                    }
                }
                if (!hit) return
                Store.p(c).edit().putString(SNAP, s.toString()).apply()
                val q = try {
                    JSONArray(Store.p(c).getString(QUEUE, "[]") ?: "[]")
                } catch (e: Exception) { Store.log(e); JSONArray()
                }
                q.put("${todayKey()}@$key")
                Store.p(c).edit().putString(QUEUE, q.toString()).apply()
            } catch (_e: Exception) { Store.log(_e) }
        }

        @JvmStatic
        @JvmOverloads
        fun updateAll(c: Context, scroll: Boolean = false) {
            TrackerWidget.updateAll(c)
            try {
                val m = AppWidgetManager.getInstance(c)
                val ids = m.getAppWidgetIds(ComponentName(c, TimelineWidget::class.java))
                if (ids == null || ids.isEmpty()) return
                for (id in ids) m.updateAppWidget(id, build(c, id, scroll))
                m.notifyAppWidgetViewDataChanged(ids, R.id.tl_list)
            } catch (_e: Exception) { Store.log(_e) }
        }

        @JvmStatic
        fun schedule(c: Context) {
            try {
                val m = AppWidgetManager.getInstance(c)
                val ids = m.getAppWidgetIds(ComponentName(c, TimelineWidget::class.java))
                val am = Store.am(c)
                val `in` = Intent(c, TimelineWidget::class.java).setAction(ACT_REFRESH)
                val pi = PendingIntent.getBroadcast(c, 31, `in`, Store.flags())
                val other = m.getAppWidgetIds(ComponentName(c, TrackerWidget::class.java))
                if ((ids == null || ids.isEmpty()) && (other == null || other.isEmpty())) {
                    am.cancel(pi)
                    return
                }
                val now = Calendar.getInstance()
                val mid = Calendar.getInstance().apply {
                    add(Calendar.DAY_OF_YEAR, 1)
                    set(Calendar.HOUR_OF_DAY, 0)
                    set(Calendar.MINUTE, 1)
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                }
                var best = mid.timeInMillis
                val s = snap(c)
                val rows = if (fresh(s)) s?.optJSONArray("rows") else null
                if (rows != null) {
                    val nm = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
                    for (i in 0 until rows.length()) {
                        val mm = rows.getJSONObject(i).optInt("m", -1)
                        if (mm > nm) {
                            val t = Calendar.getInstance().apply {
                                set(Calendar.HOUR_OF_DAY, mm / 60)
                                set(Calendar.MINUTE, mm % 60)
                                set(Calendar.SECOND, 5)
                                set(Calendar.MILLISECOND, 0)
                            }
                            if (t.timeInMillis < best) best = t.timeInMillis
                        }
                    }
                }
                Store.setAt(am, best, pi)
            } catch (_e: Exception) { Store.log(_e) }
        }

        @JvmStatic
        fun build(c: Context, id: Int, scroll: Boolean): RemoteViews {
            val rv = RemoteViews(c.packageName, R.layout.widget_timeline)
            val si = Intent(c, TimelineService::class.java).apply {
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
                data = Uri.parse(toUri(Intent.URI_INTENT_SCHEME))
            }
            @Suppress("DEPRECATION")
            rv.setRemoteAdapter(R.id.tl_list, si)

            var fl = PendingIntent.FLAG_UPDATE_CURRENT
            if (Build.VERSION.SDK_INT >= 31) fl = fl or PendingIntent.FLAG_MUTABLE
            val ti = Intent(c, TimelineWidget::class.java).setPackage(c.packageName).setAction(ACT_TOGGLE)
            rv.setPendingIntentTemplate(R.id.tl_list, PendingIntent.getBroadcast(c, 30, ti, fl))

            val ex = PendingIntent.getBroadcast(
                c, 34, Intent(c, TimelineWidget::class.java).setAction(ACT_EXPAND), Store.flags()
            )
            rv.setOnClickPendingIntent(R.id.tl_head, ex)
            rv.setOnClickPendingIntent(R.id.tl_title, ex)
            rv.setOnClickPendingIntent(R.id.tl_chev, ex)
            rv.setOnClickPendingIntent(R.id.tl_one, ex)
            rv.setOnClickPendingIntent(
                R.id.tl_app,
                PendingIntent.getActivity(c, 32, Intent(c, MainActivity::class.java), Store.flags())
            )

            var title = "Timeline"
            var prog = ""
            val s = snap(c)
            try {
                val n = Calendar.getInstance()
                val mo = arrayOf(
                    "yanvar", "fevral", "mart", "aprel", "may", "iyun",
                    "iyul", "avgust", "sentabr", "oktabr", "noyabr", "dekabr"
                )
                title = "Timeline · ${n.get(Calendar.DAY_OF_MONTH)}-${mo[n.get(Calendar.MONTH)]}"
                val rows = if (fresh(s)) s?.optJSONArray("rows") else null
                if (rows != null) {
                    var tot = 0
                    var dn = 0
                    for (i in 0 until rows.length()) {
                        val r = rows.getJSONObject(i)
                        if (r.optString("k").isEmpty()) continue
                        tot++
                        if (r.optInt("x", 0) == 1) dn++
                    }
                    if (tot > 0) prog = "$dn / $tot"
                }
            } catch (_e: Exception) { Store.log(_e) }
            rv.setTextViewText(R.id.tl_title, title)
            rv.setTextViewText(R.id.tl_prog, prog)
            val p = prog.split("/").mapNotNull { it.trim().toIntOrNull() }
            rv.setProgressBar(R.id.tl_bar, if (p.size == 2) p[1] else 1, if (p.size == 2) p[0] else 0, false)
            rv.setViewVisibility(R.id.tl_pbox, if (prog.isNotEmpty()) View.VISIBLE else View.GONE)
            rv.setTextViewText(R.id.tl_sal, "Alloohumma solli 'alaa Muhammadin va a'laa aali Muhammad")
            rv.setViewVisibility(R.id.tl_prog, if (prog.isNotEmpty()) View.VISIBLE else View.GONE)

            val open = isOpen(c)
            val cu = current(c, s)
            rv.setViewVisibility(R.id.tl_one, if (open) View.GONE else View.VISIBLE)
            rv.setViewVisibility(R.id.tl_list, if (open) View.VISIBLE else View.GONE)
            rv.setImageViewResource(R.id.tl_chev, if (open) R.drawable.tl_chev_up else R.drawable.w_next)
            if (open) {
                if (scroll) {
                    try {
                        rv.setScrollPosition(R.id.tl_list, maxOf(0, cu.idx - 1))
                    } catch (_e: Exception) { Store.log(_e) }
                }
            } else {
                rv.setTextViewText(R.id.tl_sec, secLabel(s, cu, true))
                rv.setViewVisibility(R.id.tl_sec, if (cu.sec.isNotEmpty()) View.VISIBLE else View.GONE)
                rv.setTextViewText(R.id.tl_cur, cu.text)
                rv.setTextViewText(R.id.tl_sub, cu.sub)
                rv.setViewVisibility(R.id.tl_sub, if (cu.sub.isNotEmpty()) View.VISIBLE else View.GONE)
                if (cu.key.isNotEmpty()) {
                    rv.setViewVisibility(R.id.tl_ck_one, View.VISIBLE)
                    rv.setImageViewResource(R.id.tl_ck_one, R.drawable.w_ck)
                    val tg = Intent(c, TimelineWidget::class.java).setAction(ACT_TOGGLE).putExtra("k", cu.key)
                    rv.setOnClickPendingIntent(R.id.tl_ck_one, PendingIntent.getBroadcast(c, 33, tg, fl))
                } else if (cu.done) {
                    rv.setViewVisibility(R.id.tl_ck_one, View.VISIBLE)
                    rv.setImageViewResource(R.id.tl_ck_one, R.drawable.tl_ck_on)
                    rv.setOnClickPendingIntent(R.id.tl_ck_one, ex)
                } else {
                    rv.setViewVisibility(R.id.tl_ck_one, View.GONE)
                }
                if (cu.skipKey.isNotEmpty()) {
                    rv.setViewVisibility(R.id.tl_skip, View.VISIBLE)
                    val sg = Intent(c, TimelineWidget::class.java).setAction(ACT_SKIP).putExtra("k", cu.skipKey)
                    rv.setOnClickPendingIntent(R.id.tl_skip, PendingIntent.getBroadcast(c, 35, sg, fl))
                } else {
                    rv.setViewVisibility(R.id.tl_skip, View.GONE)
                }
            }
            return rv
        }
    }
}
