package uz.sanalar.app

import java.util.Calendar
import java.util.GregorianCalendar
import java.util.TimeZone
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LogicExtraTest {
    private fun at(day: Int, hour: Int, minute: Int): Calendar =
        GregorianCalendar(TimeZone.getTimeZone("UTC")).apply {
            clear()
            set(2027, Calendar.JANUARY, day, hour, minute)
        }

    private val times = listOf("05:00", "12:30", "18:00")

    private fun next(now: Calendar, list: List<String> = times) =
        Logic.nextTime(now.timeInMillis, now) { list }

    @Test
    fun dayKeyIsZeroPadded() {
        assertEquals("2027-01-05", Logic.dayKey(at(5, 0, 0)))
    }

    @Test
    fun nextTimeToday() {
        val n = next(at(1, 10, 0))!!
        assertEquals("2027-01-01", n.day)
        assertEquals(1, n.index)
        assertEquals(at(1, 12, 30).timeInMillis, n.at)
    }

    @Test
    fun nextTimeExcludesCurrentMinute() {
        assertEquals(2, next(at(1, 12, 30))!!.index)
    }

    @Test
    fun nextTimeRollsOverToTomorrow() {
        val n = next(at(1, 20, 0))!!
        assertEquals("2027-01-02", n.day)
        assertEquals(0, n.index)
    }

    @Test
    fun nextTimePicksEarliestFromUnsortedList() {
        assertEquals(1, next(at(1, 1, 0), listOf("18:00", " 05 : 00 "))!!.index)
    }

    @Test
    fun nextTimeUsesEachDaysOwnList() {
        val now = at(1, 20, 0)
        val n = Logic.nextTime(now.timeInMillis, now) {
            if (it == "2027-01-02") listOf("06:15") else times
        }!!
        assertEquals(at(2, 6, 15).timeInMillis, n.at)
    }

    @Test
    fun nextTimeWithoutTimesIsNull() {
        assertNull(next(at(1, 10, 0), emptyList()))
    }

    @Test
    fun pauseRoundsToNearestSecond() {
        assertEquals(90L, Logic.pausedSecs(false, 189_500L, 100_000L))
        assertEquals(90L, Logic.pausedSecs(false, 190_400L, 100_000L))
        assertEquals(12L, Logic.pausedSecs(true, 88_000L, 100_000L))
    }

    @Test
    fun resumeRestoresRemainingAndElapsed() {
        assertEquals(190_000L, Logic.resumeAt(false, 90, 100_000L))
        assertEquals(10_000L, Logic.resumeAt(true, 90, 100_000L))
    }

    @Test
    fun mmssDoesNotWrapAtOneHour() {
        assertEquals("00:05", Logic.mmss(5))
        assertEquals("62:05", Logic.mmss(3725))
    }

    private fun sec(title: String, minute: Int, marked: Boolean = false) =
        Logic.Row(true, minute, marked, title)

    private val task = Logic.Row(false, -1, false, "vazifa")
    private val rows = listOf(sec("Bomdod", 300), task, sec("Peshin", 750), task, sec("Asr", 960))

    @Test
    fun sectionFollowsClock() {
        assertEquals(-1, Logic.currentSection(rows, 299, emptySet()).index)
        assertEquals(0, Logic.currentSection(rows, 300, emptySet()).index)
        assertEquals(2, Logic.currentSection(rows, 800, emptySet()).index)
        assertTrue(Logic.currentSection(rows, 0, emptySet()).timed)
    }

    @Test
    fun skippedSectionsMoveForward() {
        assertEquals(4, Logic.currentSection(rows, 300, setOf("s:Bomdod", "s:Peshin")).index)
        assertEquals(4, Logic.currentSection(rows, 1000, setOf("s:Asr")).index)
    }

    @Test
    fun untimedSectionsUseMarkedOne() {
        val s = Logic.currentSection(listOf(sec("a", -1), sec("b", -1, true)), 500, emptySet())
        assertEquals(1, s.index)
        assertFalse(s.timed)
    }

    @Test
    fun rgbaIsParsed() {
        assertArrayEquals(intArrayOf(255, 1, 2, 3), Logic.parseRgba("rgb(1, 2, 3)"))
        assertArrayEquals(intArrayOf(128, 10, 20, 30), Logic.parseRgba("rgba(10,20,30,0.5)"))
        assertArrayEquals(intArrayOf(255, 1, 2, 3), Logic.parseRgba("rgb(1 2 3 / 1)"))
        assertNull(Logic.parseRgba("red"))
    }
}
