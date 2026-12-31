package uz.sanalar.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class RulesTest {
    private fun counter() = Rules.PressCounter(3, 650)

    @Test
    fun threeFastPressesFire() {
        val c = counter()
        assertFalse(c.press(1_000))
        assertFalse(c.press(1_300))
        assertTrue(c.press(1_600))
    }

    @Test
    fun windowBoundaryIsInclusive() {
        val c = counter()
        c.press(1_000)
        c.press(1_650)
        assertTrue(c.press(2_300))
    }

    @Test
    fun slowPressRestartsSeries() {
        val c = counter()
        c.press(1_000)
        c.press(1_100)
        assertTrue(c.startsSeries(1_751))
        assertFalse(c.press(1_751))
        assertFalse(c.press(1_800))
        assertTrue(c.press(1_900))
    }

    @Test
    fun counterResetsAfterFiring() {
        val c = counter()
        c.press(1_000)
        c.press(1_100)
        c.press(1_200)
        assertFalse(c.press(1_250))
        assertFalse(c.press(1_300))
        assertTrue(c.press(1_350))
    }

    @Test
    fun legacyKeysAreRecognised() {
        listOf("blk_1", "al_x", "sx_", "sb_a", "rel_2", "pg_3", "nf_4", "nf", "nfAllow")
            .forEach { assertTrue(it, Rules.isLegacyKey(it)) }
    }

    @Test
    fun currentKeysAreKept() {
        listOf("ast_on", "lockscr", "notifs", "nfx", "zk_pending", "defaults_v1", "")
            .forEach { assertFalse(it, Rules.isLegacyKey(it)) }
    }

    @Test
    fun errorTextIsShortened() {
        assertEquals("E", Rules.shortErr("E", null))
        assertEquals("E: boom", Rules.shortErr("E", "boom"))
        assertEquals(90, Rules.shortErr("E", "x".repeat(200)).length)
    }

    @Test
    fun alarmOnlyForRunningTimerWithSound() {
        assertTrue(Rules.shouldRing(true, false, false, true, 10, 5))
        assertFalse(Rules.shouldRing(false, false, false, true, 10, 5))
        assertFalse(Rules.shouldRing(true, true, false, true, 10, 5))
        assertFalse(Rules.shouldRing(true, false, true, true, 10, 5))
        assertFalse(Rules.shouldRing(true, false, false, false, 10, 5))
        assertFalse(Rules.shouldRing(true, false, false, true, 5, 5))
    }

    @Test
    fun focusNotificationVisibility() {
        assertFalse(Rules.focusVisible(false, true, true, 10, 5))
        assertFalse(Rules.focusVisible(true, false, false, 5, 5))
        assertTrue(Rules.focusVisible(true, false, false, 6, 5))
        assertTrue(Rules.focusVisible(true, true, false, 0, 5))
        assertTrue(Rules.focusVisible(true, false, true, 0, 5))
    }

    private val sections = listOf(false, true, false, false, true, false)

    @Test
    fun rangeOfCurrentSection() {
        assertEquals(1 until 4, Rules.sectionRange(sections, 1, true))
        assertEquals(4 until 6, Rules.sectionRange(sections, 4, true))
    }

    @Test
    fun rangeBeforeFirstSection() {
        assertEquals(0 until 1, Rules.sectionRange(sections, -1, true))
    }

    @Test
    fun rangeWithoutTimesIsWholeList() {
        assertEquals(0 until 6, Rules.sectionRange(sections, -1, false))
        assertEquals(0 until 2, Rules.sectionRange(listOf(false, false), -1, true))
        assertEquals(0 until 0, Rules.sectionRange(emptyList(), -1, true))
    }
}
