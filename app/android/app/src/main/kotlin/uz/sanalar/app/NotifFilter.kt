package uz.sanalar.app

import android.app.Notification
import android.content.Context
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONArray
import org.json.JSONObject

class NotifFilter : NotificationListenerService() {
    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        try {
            if (sbn == null || !Sess.flag(this, "nf", false)) return
            val pkg = sbn.packageName ?: return
            if (pkg == packageName) return
            val n = sbn.notification ?: return
            if (sbn.isOngoing || (n.flags and Notification.FLAG_FOREGROUND_SERVICE) != 0) return
            val cat = n.category
            if (Notification.CATEGORY_CALL == cat || Notification.CATEGORY_ALARM == cat
                || Notification.CATEGORY_REMINDER == cat || Notification.CATEGORY_NAVIGATION == cat
                || Notification.CATEGORY_TRANSPORT == cat || Notification.CATEGORY_PROGRESS == cat
                || Notification.CATEGORY_SYSTEM == cat
            ) return
            if (pkg == "android" || pkg.startsWith("com.android.systemui") || pkg.contains("dialer")
                || pkg.contains("telecom") || pkg.contains("incallui") || pkg.contains("emergency")
            ) return
            if (Sess.set(this, "nfAllow").contains(pkg)) return
            var title = ""
            var text = ""
            var name = pkg
            val e = n.extras
            if (e != null) {
                e.getCharSequence(Notification.EXTRA_TITLE)?.let { title = it.toString() }
                e.getCharSequence(Notification.EXTRA_TEXT)?.let { text = it.toString() }
            }
            try {
                val pm = packageManager
                name = pm.getApplicationInfo(pkg, 0).loadLabel(pm).toString()
            } catch (_: Exception) {
            }
            log(this, pkg, name, title, text)
            cancelNotification(sbn.key)
        } catch (_: Throwable) {
        }
    }

    companion object {
        @Synchronized
        @JvmStatic
        fun log(c: Context, pkg: String, name: String, t: String, x: String) {
            try {
                val old = JSONArray(Store.p(c).getString("nf_log", "[]") ?: "[]")
                val nw = JSONArray()
                nw.put(
                    JSONObject()
                        .put("p", pkg)
                        .put("a", name)
                        .put("t", cut(t))
                        .put("x", cut(x))
                        .put("w", System.currentTimeMillis())
                )
                var i = 0
                while (i < old.length() && nw.length() < 100) {
                    nw.put(old.get(i))
                    i++
                }
                Store.p(c).edit().putString("nf_log", nw.toString()).apply()
            } catch (_: Exception) {
            }
        }

        private fun cut(s: String): String = if (s.length > 160) s.substring(0, 160) else s

        @JvmStatic
        fun get(c: Context): String = Store.p(c).getString("nf_log", "[]") ?: "[]"

        @JvmStatic
        fun clear(c: Context) {
            Store.p(c).edit().putString("nf_log", "[]").apply()
        }

        @JvmStatic
        fun enabled(c: Context): Boolean {
            return try {
                val s = Settings.Secure.getString(c.contentResolver, "enabled_notification_listeners")
                s != null && s.contains(c.packageName)
            } catch (_: Exception) {
                false
            }
        }
    }
}
