package uz.sanalar.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Telefon qayta yoqilganda, ilova yangilanganda, soat/vaqt zonasi o'zgarganda yoki
 * aniq signal ruxsati o'zgarganda barcha budilnik va bildirishnomalarni qayta rejalashtiradi.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent?) {
        val a = i?.action
        val boot = a != null && (a == Intent.ACTION_BOOT_COMPLETED
                || a == "android.intent.action.LOCKED_BOOT_COMPLETED"
                || a == "android.intent.action.QUICKBOOT_POWERON"
                || a == "com.htc.intent.action.QUICKBOOT_POWERON")
        val restart = boot || (a != null && a == Intent.ACTION_MY_PACKAGE_REPLACED)
        try { Notif.channels(c) } catch (_: Exception) {}
        try { Store.scheduleNotifs(c, true, restart) } catch (_: Exception) {}
        try { LockService.ensure(c) } catch (_: Exception) {}
        try { TrackerWidget.updateAll(c) } catch (_: Exception) {}
        try {
            TimelineWidget.updateAll(c, true)
            TimelineWidget.schedule(c)
        } catch (_: Exception) {}
    }
}
