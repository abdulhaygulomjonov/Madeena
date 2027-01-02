package uz.sanalar.app

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class NativeContractsTest {
    private val mainDir = File("src/main/kotlin/uz/sanalar/app")

    @Test
    fun nativeApiSupportsSetSecure() {
        val f = File(mainDir, "NativeApi.kt")
        if (!f.exists()) return
        val txt = f.readText()
        assertTrue(txt.contains("\"setSecure\""))
        assertTrue(txt.contains("FLAG_SECURE"))
    }

    @Test
    fun appCheckChecksBoundsBeforeSplitIndex() {
        val f = File(mainDir, "AppCheck.kt")
        if (!f.exists()) return
        assertTrue(f.readText().contains("parts.size < 4"))
    }

    @Test
    fun zikrVolReleasesWakeLock() {
        val f = File(mainDir, "ZikrVol.kt")
        if (!f.exists()) return
        val txt = f.readText()
        assertTrue(txt.contains("it.release()"))
        assertFalse(txt.contains("SCREEN_DIM_WAKE_LOCK"))
    }

    @Test
    fun timelineWidgetScopesMutableIntent() {
        val f = File(mainDir, "TimelineWidget.kt")
        if (!f.exists()) return
        assertTrue(f.readText().contains("setPackage(c.packageName)"))
    }

    @Test
    fun crashActivityGuardsRawLog() {
        val f = File(mainDir, "CrashActivity.kt")
        if (!f.exists()) return
        assertTrue(f.readText().contains("if (rawLog.isNotEmpty() && isDebug)"))
    }
}
