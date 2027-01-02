package uz.sanalar.app

import java.util.Calendar
import java.util.regex.Pattern
import kotlin.math.roundToInt

/**
 * Android'ga bog'liq bo'lmagan mantiq: JVM unit testlarida (src/test) tekshiriladi.
 * Bu yerga `android.*` yoki `org.json` import qilinmaydi.
 */
object Logic {
    /** Band bo'lmagan so'rov kodini tanlaydi va [used] ga qo'shadi. */
    fun freeCode(id: String, used: MutableSet<Int>): Int {
        var code = ("n$id").hashCode()
        while (!used.add(code)) code++
        return code
    }

    /** Muddati kelgan bildirishnoma: ko'rsatiladimi yoki faqat "ko'rsatilgan" deb belgilanadimi. */
    class Due<T>(val item: T, val show: Boolean)

    /**
     * [items] ichidan [catchUpMs] oralig'ida muddati kelganlarini vaqt bo'yicha qaytaradi.
     * Eskirganlardan ([freshMs] dan oldingi) faqat eng oxirgisi, [allowStale] bo'lsa, ko'rsatiladi;
     * yangilardan eng ko'pi [maxFresh] tasi.
     */
    fun <T> planDue(
        items: List<T>,
        now: Long,
        allowStale: Boolean,
        catchUpMs: Long,
        freshMs: Long,
        maxFresh: Int,
        ts: (T) -> Long
    ): List<Due<T>> {
        val due = items.filter { ts(it) > 0 && ts(it) <= now && now - ts(it) <= catchUpMs }
        val (fresh, stale) = due.sortedBy(ts).partition { now - ts(it) <= freshMs }
        val skip = maxOf(0, fresh.size - maxFresh)
        return stale.mapIndexed { i, x -> Due(x, allowStale && i == stale.size - 1) } +
            fresh.mapIndexed { i, x -> Due(x, i >= skip) }
    }

    /**
     * Ko'rsatilgan bildirishnomalar jurnali. [key] allaqachon bo'lsa `null`;
     * aks holda [limitTs] dan eski yozuvlarsiz, [max] tagacha yangi ro'yxat.
     */
    fun claim(shown: List<String>, key: String, limitTs: Long, max: Int): List<String>? {
        if (key in shown) return null
        val keep = shown.filter {
            val t = it.substringAfterLast('|', "").toLongOrNull() ?: 0L
            t <= 0 || t >= limitTs
        }
        return (keep + key).takeLast(max)
    }

    /** Bugungi (`day@kalit`) o'tkazib yuborishlar ro'yxatiga [key] qo'shadi, eskilarini tashlaydi. */
    fun addSkip(old: List<String>, day: String, key: String): List<String> =
        old.filter { it.startsWith("$day@") } + "$day@$key"

    fun skipsOf(all: List<String>, day: String): Set<String> =
        all.filter { it.startsWith("$day@") }.map { it.substring(day.length + 1) }.toSet()

    /** `yyyy-MM-dd` ko'rinishidagi kun kaliti. */
    fun dayKey(c: Calendar): String = String.format(
        "%04d-%02d-%02d",
        c.get(Calendar.YEAR), c.get(Calendar.MONTH) + 1, c.get(Calendar.DAY_OF_MONTH)
    )

    class Next(val day: String, val index: Int, val at: Long)

    /**
     * [today]dan boshlab 7 kun oldinga qarab, [now]dan keyingi eng yaqin `HH:mm` vaqtni topadi.
     * [timesFor] berilgan kunning vaqtlarini qaytaradi.
     */
    fun nextTime(now: Long, today: Calendar, timesFor: (String) -> List<String>): Next? {
        for (off in 0..7) {
            val day = (today.clone() as Calendar).apply { add(Calendar.DAY_OF_YEAR, off) }
            val key = dayKey(day)
            var found: Next? = null
            timesFor(key).forEachIndexed { i, time ->
                val a = time.split(":")
                val x = (day.clone() as Calendar).apply {
                    set(Calendar.HOUR_OF_DAY, a[0].trim().toInt())
                    set(Calendar.MINUTE, a[1].trim().toInt())
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                }.timeInMillis
                val best = found
                if (x > now && (best == null || x < best.at)) found = Next(key, i, x)
            }
            if (found != null) return found
        }
        return null
    }

    /** Pauzadan davom etganda taymerning yangi tayanch vaqti. */
    fun resumeAt(stopwatch: Boolean, secs: Long, now: Long): Long =
        if (stopwatch) now - secs * 1000 else now + secs * 1000

    /** Pauza bosilganda saqlanadigan soniyalar (yaxlitlangan). */
    fun pausedSecs(stopwatch: Boolean, at: Long, now: Long): Long =
        ((if (stopwatch) now - at else at - now) + 500) / 1000

    fun mmss(secs: Long): String = String.format("%02d:%02d", secs / 60, secs % 60)

    /** Timeline qatori: [isSection] bo'lsa namoz bo'limi sarlavhasi. */
    class Row(val isSection: Boolean, val minute: Int, val marked: Boolean, val title: String)

    /** [index] topilmasa -1; [timed] bo'limlarda vaqt borligini bildiradi. */
    class Section(val index: Int, val timed: Boolean)

    fun currentSection(rows: List<Row>, nowMinute: Int, skipped: Set<String>): Section {
        var cur = -1
        var timed = false
        rows.forEachIndexed { i, r ->
            if (r.isSection && r.minute >= 0) {
                timed = true
                if (r.minute <= nowMinute) cur = i
            }
        }
        if (!timed) cur = rows.indexOfFirst { it.isSection && it.marked }
        // O'tkazib yuborilgan namoz bo'limlaridan keyingisiga o'tamiz.
        while (cur >= 0 && "s:${rows[cur].title}" in skipped) {
            var next = -1
            for (j in cur + 1 until rows.size) {
                if (rows[j].isSection) {
                    next = j
                    break
                }
            }
            if (next < 0) break
            cur = next
        }
        return Section(cur, timed)
    }

    /** `rgb()` / `rgba()` matnidan [a, r, g, b]; mos kelmasa `null`. */
    fun parseRgba(v: String): IntArray? {
        val m = RGBA.matcher(v)
        if (!m.find()) return null
        val a = m.group(4)?.let { (it.toFloat() * 255f).roundToInt() } ?: 255
        val r = m.group(1)?.toIntOrNull() ?: return null
        val g = m.group(2)?.toIntOrNull() ?: return null
        val b = m.group(3)?.toIntOrNull() ?: return null
        return intArrayOf(a, r, g, b)
    }

    private val RGBA: Pattern =
        Pattern.compile("rgba?\\(\\s*(\\d+)[ ,]+(\\d+)[ ,]+(\\d+)(?:[ ,/]+([0-9.]+))?\\s*\\)")
}
