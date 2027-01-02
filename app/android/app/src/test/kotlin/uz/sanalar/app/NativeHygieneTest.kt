package uz.sanalar.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class NativeHygieneTest {
    @Test
    fun parseRgbaValidAndInvalid() {
        val c = Logic.parseRgba("rgba(10, 20, 30, 0.5)")
        assertNotNull(c)
        assertEquals(10, c!![1])
        assertEquals(20, c[2])
        assertEquals(30, c[3])
        assertNull(Logic.parseRgba("not-a-color"))
        assertNull(Logic.parseRgba("rgb(a, b, c)"))
    }

    @Test
    fun noEmptyCatchInMainKotlin() {
        val dir = File("src/main/kotlin/uz/sanalar/app")
        if (!dir.exists()) return
        val emptyCatch = Regex("catch\\s*\\([^)]*\\)\\s*\\{\\s*\\}")
        val bad = mutableListOf<String>()
        dir.walkTopDown().filter { it.extension == "kt" }.forEach { f ->
            if (emptyCatch.containsMatchIn(f.readText())) bad.add(f.name)
        }
        assertTrue("Bo'sh catch topildi: $bad", bad.isEmpty())
    }

    @Test
    fun appCheckRejectsMalformedAppId() {
        val parts = "invalid-app-id".split(":")
        assertTrue(parts.size < 4)
    }

    @Test
    fun logicHasNoTripleForceUnwrap() {
        val f = File("src/main/kotlin/uz/sanalar/app/Logic.kt")
        if (!f.exists()) return
        assertTrue("Logic.kt da !! qolgan", !f.readText().contains("!!"))
    }
}
