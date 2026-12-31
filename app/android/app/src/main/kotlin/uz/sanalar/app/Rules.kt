package uz.sanalar.app

/** Android'siz qoidalar: JVM testlarida tekshiriladi. */
object Rules {
    /** Ketma-ket tez bosishlarni sanaydi (zikr rejimi: [need] marta, oralig'i [windowMs] dan oshmasin). */
    class PressCounter(private val need: Int, private val windowMs: Long) {
        private var presses = 0
        private var lastAt = 0L

        /** [now] yangi ketma-ketlikni boshlaydimi. */
        fun startsSeries(now: Long): Boolean = now - lastAt > windowMs

        /** Bosishni qayd etadi; [need] ga yetganda `true` qaytarib, sanoqni nollaydi. */
        fun press(now: Long): Boolean {
            if (startsSeries(now)) presses = 0
            lastAt = now
            presses++
            if (presses < need) return false
            presses = 0
            return true
        }
    }

    /** Eski versiyalardan qolgan, o'chirilishi kerak bo'lgan sozlama kaliti. */
    fun isLegacyKey(k: String): Boolean =
        listOf("blk_", "al_", "sx_", "sb_", "rel_", "pg_", "nf_").any { k.startsWith(it) } ||
            k == "nf" || k == "nfAllow"

    /** Xato matnining [max] belgidan oshmaydigan qisqa ko'rinishi. */
    fun shortErr(name: String, message: String?, max: Int = 90): String =
        (name + if (message == null) "" else ": $message").take(max)

    /** Fokus tugashida budilnik qo'yiladimi. */
    fun shouldRing(on: Boolean, paused: Boolean, stopwatch: Boolean, sound: Boolean, at: Long, now: Long): Boolean =
        on && !paused && !stopwatch && sound && at > now

    /** Fokus bildirishnomasi ko'rinib turishi kerakmi. */
    fun focusVisible(on: Boolean, stopwatch: Boolean, paused: Boolean, at: Long, now: Long): Boolean =
        on && (stopwatch || paused || at > now)

    /**
     * Joriy bo'lim qatorlari oralig'i (`until`). [cur] - joriy sarlavha indeksi (yo'q bo'lsa -1),
     * [timed] - bo'limlarda vaqt bor.
     */
    fun sectionRange(isSection: List<Boolean>, cur: Int, timed: Boolean): IntRange {
        val from = if (cur >= 0) cur else 0
        var to = isSection.size
        if (cur >= 0 || timed) {
            for (j in from + 1 until isSection.size) {
                if (isSection[j]) {
                    to = j
                    break
                }
            }
            if (cur < 0) {
                val first = isSection.indexOf(true)
                to = if (first >= 0) first else isSection.size
            }
        }
        return from until to
    }
}
