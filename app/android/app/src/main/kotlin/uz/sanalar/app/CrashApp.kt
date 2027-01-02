package uz.sanalar.app

import android.app.Application
import android.content.Context
import android.content.Intent
import android.os.Process
import java.io.BufferedReader
import java.io.FileReader
import java.io.PrintWriter
import java.io.StringWriter

/** Ilova ishga tushishida yiqilsa, xatoni alohida oynada ko'rsatadi. */
class CrashApp : Application() {
    override fun attachBaseContext(base: Context) {
        super.attachBaseContext(base)
        try {
            var pn = ""
            try {
                BufferedReader(FileReader("/proc/self/cmdline")).use { r ->
                    pn = r.readLine() ?: ""
                }
            } catch (_e: Throwable) { Store.log(_e) }
            if (pn.contains(":crash")) return
            val old = Thread.getDefaultUncaughtExceptionHandler()
            Thread.setDefaultUncaughtExceptionHandler { t, e ->
                try {
                    val sw = StringWriter()
                    e.printStackTrace(PrintWriter(sw))
                    var x = sw.toString()
                    if (x.length > 6000) x = x.substring(0, 6000)
                    val i = Intent().apply {
                        setClassName(base.packageName, "uz.sanalar.app.CrashActivity")
                        putExtra("log", x)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
                    }
                    try {
                        java.io.File(base.filesDir, "last_crash.txt").writeText(x)
                    } catch (_io: Throwable) { Store.log(_io) }
                    base.startActivity(i)
                } catch (_e: Throwable) { Store.log(_e) }
                // Tizim handleri xatoni qayd qiladi va jarayonni o'zi yakunlaydi.
                if (old != null) old.uncaughtException(t, e)
                else Process.killProcess(Process.myPid())
            }
        } catch (_e: Throwable) { Store.log(_e) }
    }
}
