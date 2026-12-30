package uz.sanalar.app

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle

/**
 * Tashqi saytlarni brauzer oynasida (Chrome Custom Tab) ochadi.
 */
object Site {
    const val TQ = "https://abdulhaygulomjonov.github.io/Tibbul-qulub/"
    const val IB = "https://abdulhaygulomjonov.github.io/ibn-sina-academy/"

    @JvmStatic
    fun open(c: Context, url: String?): Boolean {
        return try {
            if (url == null || !url.startsWith("https://")) return false
            val i = Intent(Intent.ACTION_VIEW, Uri.parse(url))
            val b = Bundle()
            b.putBinder("android.support.customtabs.extra.SESSION", null)
            i.putExtras(b)
            i.putExtra("android.support.customtabs.extra.TOOLBAR_COLOR", 0xFF8F4E26.toInt())
            i.putExtra("android.support.customtabs.extra.TITLE_VISIBILITY", 1)
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            c.startActivity(i)
            true
        } catch (_: Throwable) {
            false
        }
    }
}
