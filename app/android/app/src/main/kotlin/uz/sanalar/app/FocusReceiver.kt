package uz.sanalar.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Handler
import android.os.Looper

class FocusReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent?) {
        val act = i?.getStringExtra("act") ?: return
        if (act == "ring") ring(c.applicationContext) else FocusLive.act(c, act)
    }

    /** Oddiy "tit-tit-tit" signali, 5 soniya (har yarim soniyada bitta). */
    private fun ring(c: Context) {
        try {
            val tone = ToneGenerator(AudioManager.STREAM_ALARM, ToneGenerator.MAX_VOLUME)
            val done = goAsync()
            val h = Handler(Looper.getMainLooper())
            for (n in 0 until 10) {
                h.postDelayed({ tone.startTone(ToneGenerator.TONE_PROP_BEEP, 150) }, n * 500L)
            }
            h.postDelayed({
                tone.release()
                done.finish()
            }, 5000)
        } catch (e: Throwable) {
            Store.log(e)
        }
    }
}
