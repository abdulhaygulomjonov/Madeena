package uz.sanalar.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LogicTest {
    private val min = 60_000L
    private val now = 1_000 * min

    private fun plan(ts: List<Long>, allowStale: Boolean = false) =
        Logic.planDue(ts, now, allowStale, 45 * min, 5 * min, 5) { it }
            .map { it.item to it.show }

    @Test
    fun freeCodeResolvesCollisions() {
        val used = HashSet<Int>()
        val a = Logic.freeCode("x", used)
        val b = Logic.freeCode("x", used)
        assertEquals("nx".hashCode(), a)
        assertEquals(a + 1, b)
    }

    @Test
    fun futureZeroAndTooOldAreIgnored() {
        assertTrue(plan(listOf(now + 1, 0L, now - 46 * min)).isEmpty())
    }

    @Test
    fun boundariesAreInclusive() {
        assertEquals(listOf(now - 45 * min to false), plan(listOf(now - 45 * min)))
        assertEquals(listOf(now - 5 * min to true), plan(listOf(now - 5 * min)))
    }

    @Test
    fun onlyLatestStaleIsShownWhenAllowed() {
        val a = now - 30 * min
        val b = now - 10 * min
        assertEquals(listOf(a to false, b to false), plan(listOf(b, a)))
        assertEquals(listOf(a to false, b to true), plan(listOf(b, a), allowStale = true))
    }

    @Test
    fun atMostFiveFreshAreShownNewestWin() {
        val ts = (0L..6L).map { now - it * 1000 }
        val result = plan(ts)
        assertEquals(7, result.size)
        assertEquals(listOf(false, false, true, true, true, true, true), result.map { it.second })
        assertEquals(now, result.last().first)
    }

    @Test
    fun claimRejectsDuplicate() {
        assertNull(Logic.claim(listOf("a|5"), "a|5", 0, 10))
    }

    @Test
    fun claimDropsExpiredAndKeepsUnparsable() {
        val next = Logic.claim(listOf("old|1", "bad|x", "plain", "new|100"), "k|200", 50, 10)
        assertEquals(listOf("bad|x", "plain", "new|100", "k|200"), next)
    }

    @Test
    fun claimIsCapped() {
        assertEquals(listOf("b|2", "c|3"), Logic.claim(listOf("a|1", "b|2"), "c|3", 0, 2))
    }

    @Test
    fun skipsAreScopedToDay() {
        val list = Logic.addSkip(listOf("d1@a", "d2@b"), "d2", "c")
        assertEquals(listOf("d2@b", "d2@c"), list)
        assertEquals(setOf("b", "c"), Logic.skipsOf(list, "d2"))
        assertTrue(Logic.skipsOf(list, "d1").isEmpty())
    }
}
