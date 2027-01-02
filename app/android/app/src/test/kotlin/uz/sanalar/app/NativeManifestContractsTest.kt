package uz.sanalar.app

import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class NativeManifestContractsTest {
    private fun findRepoFile(rel: String): File {
        var dir: File? = File(".").absoluteFile
        while (dir != null) {
            val cand = File(dir, rel)
            if (cand.exists()) return cand
            dir = dir.parentFile
        }
        return File(rel)
    }

    @Test
    fun allManifestComponentsHaveExplicitKeepRules() {
        val manifest = findRepoFile("app/android/app/src/main/AndroidManifest.xml").readText()
        val proguard = findRepoFile("app/android/app/proguard-rules.pro").readText()
        val regex = Regex("android:name=\"(\\.[A-Za-z0-9_]+)\"")
        val names = regex.findAll(manifest).map { "uz.sanalar.app" + it.groupValues[1] }.toSet()
        for (fqcn in names) {
            assertTrue("Missing ProGuard keep rule for $fqcn", proguard.contains(fqcn))
        }
    }

    @Test
    fun backupRulesExcludeSensitivePrefs() {
        val backup = findRepoFile("app/android/app/src/main/res/xml/backup_rules.xml").readText()
        assertTrue(backup.contains("gauth.xml"))
        assertTrue(backup.contains("no_backup_secrets.xml"))
        assertTrue(backup.contains("pin_secrets.xml"))
    }
}
