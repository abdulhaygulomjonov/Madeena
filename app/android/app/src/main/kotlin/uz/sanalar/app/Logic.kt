package uz.sanalar.app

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
}
