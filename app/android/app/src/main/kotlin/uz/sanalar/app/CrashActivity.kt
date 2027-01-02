package uz.sanalar.app

import android.app.Activity
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.pm.ApplicationInfo
import android.os.Bundle
import android.util.Log
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

class CrashActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val rawLog = intent.getStringExtra("log").orEmpty()
        val isDebug = (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        if (rawLog.isNotEmpty() && isDebug) {
            Log.e("MadeenaCrash", rawLog.take(1500))
        }
        val shownText = if (isDebug) {
            rawLog
        } else {
            val firstLine = rawLog.lineSequence().firstOrNull()?.take(180).orEmpty()
            "Ilovada kutilmagan xatolik yuz berdi. Ma'lumotlaringiz saqlangan.\n\nKod: " +
                (if (firstLine.isEmpty()) "Noma'lum xato" else firstLine.substringBefore(':'))
        }
        val l = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(32, 96, 32, 32)
        }
        val h = TextView(this).apply {
            text = if (isDebug) {
                "Ilova yiqildi (Debug):"
            } else {
                "Ilova kutilmaganda to'xtadi. Muammoni yuborish uchun xatoni nusxalashingiz mumkin:"
            }
            textSize = 16f
        }
        l.addView(h)
        val cp = Button(this).apply {
            text = "Xatoni nusxalash"
            setOnClickListener {
                (getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager)
                    .setPrimaryClip(ClipData.newPlainText("madeena_error", shownText))
            }
        }
        l.addView(cp)
        val sv = ScrollView(this)
        val t = TextView(this).apply {
            text = shownText
            textSize = 13f
            setTextIsSelectable(true)
        }
        sv.addView(t)
        l.addView(sv)
        setContentView(l)
    }
}
