package uz.sanalar.app

import android.app.Activity
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.os.Bundle
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

class CrashActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val log = intent.getStringExtra("log").toString()
        val l = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(24, 80, 24, 24)
        }
        val h = TextView(this).apply {
            text = "Ilova yiqildi. Shu matnning skrinshotini yuboring:"
            textSize = 16f
        }
        l.addView(h)
        val cp = Button(this).apply {
            text = "Nusxalash"
            setOnClickListener {
                (getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager)
                    .setPrimaryClip(ClipData.newPlainText("log", log))
            }
        }
        l.addView(cp)
        val sv = ScrollView(this)
        val t = TextView(this).apply {
            text = log
            textSize = 11f
            setTextIsSelectable(true)
        }
        sv.addView(t)
        l.addView(sv)
        setContentView(l)
    }
}
