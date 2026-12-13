package uz.sanalar.app

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

/** Push holati alohida faylda saqlanadi: backup va Drive sinxroniga kirmaydi. */
object Push {
    const val CHANNEL = "push"

    private fun sp(c: Context) = c.getSharedPreferences("push", Context.MODE_PRIVATE)

    fun available(c: Context): Boolean = try {
        FirebaseApp.getApps(c).isNotEmpty() || FirebaseApp.initializeApp(c) != null
    } catch (_: Throwable) { false }

    fun state(c: Context): Map<String, Any> {
        var device = sp(c).getString("device", "") ?: ""
        if (device.isEmpty()) {
            device = UUID.randomUUID().toString()
            sp(c).edit().putString("device", device).apply()
        }
        return mapOf(
            "available" to available(c),
            "on" to sp(c).getBoolean("on", false),
            "uid" to (sp(c).getString("uid", "") ?: ""),
            "device" to device,
        )
    }

    fun save(c: Context, on: Boolean, uid: String) {
        sp(c).edit().putBoolean("on", on).putString("uid", uid).apply()
    }

    fun token(c: Context, result: MethodChannel.Result) {
        if (!available(c)) return result.success(null)
        Notif.channels(c)
        val fm = FirebaseMessaging.getInstance()
        fm.isAutoInitEnabled = true
        fm.token.addOnCompleteListener { result.success(if (it.isSuccessful) it.result else null) }
    }

    fun delete(c: Context, result: MethodChannel.Result) {
        if (!available(c)) return result.success(true)
        val fm = FirebaseMessaging.getInstance()
        fm.isAutoInitEnabled = false
        fm.deleteToken().addOnCompleteListener { result.success(it.isSuccessful) }
    }

    fun enabled(c: Context) = sp(c).getBoolean("on", false)
}

/** Fonda/yopiq holatda xabarni OS o'zi ko'rsatadi; bu yerga faqat oldingi planda keladi. */
class PushService : FirebaseMessagingService() {
    override fun onMessageReceived(m: RemoteMessage) {
        if (!Push.enabled(this)) return
        val title = m.data["title"] ?: return
        val body = m.data["body"] ?: return
        val id = m.data["mid"] ?: return
        Notif.channels(this)
        val open = Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val n = Notif.brand(this, Notif.builder(this, Push.CHANNEL))
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(android.app.Notification.BigTextStyle().bigText(body))
            .setContentIntent(PendingIntent.getActivity(this, 3, open, Store.flags()))
            .setAutoCancel(true)
            .build()
        // tag = xabar ID: takror kelsa yangi bildirishnoma paydo bo'lmaydi.
        (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).notify(id, 0, n)
    }
}
