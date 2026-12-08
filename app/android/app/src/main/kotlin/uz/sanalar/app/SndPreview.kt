package uz.sanalar.app

import android.content.Context
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Handler
import android.os.Looper

/** Sozlamalarda budilnik musiqasini eshitib ko'rish (8 soniya, yana bosilsa to'xtaydi). */
object SndPreview {
    private var mp: MediaPlayer? = null
    private var ctx: Context? = null
    private var prev: Int = -1
    private val h = Handler(Looper.getMainLooper())
    private val stopper = Runnable { stop() }

    @Synchronized
    @JvmStatic
    fun toggle(c: Context) {
        val appCtx = c.applicationContext
        ctx = appCtx
        if (mp != null) {
            stop()
            return
        }
        try {
            val am = appCtx.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            prev = am.getStreamVolume(AudioManager.STREAM_ALARM)
            am.setStreamVolume(AudioManager.STREAM_ALARM, am.getStreamMaxVolume(AudioManager.STREAM_ALARM), 0)
            val player = MediaPlayer()
            Store.setSource(appCtx, player)
            player.setAudioAttributes(Store.alarmAttrs())
            player.isLooping = true
            val g = Store.gain(Store.sndInt(appCtx, "vol", 100) / 100f)
            player.setVolume(g, g)
            player.prepare()
            player.start()
            mp = player
            h.postDelayed(stopper, 8000)
        } catch (_: Exception) {
            stop()
        }
    }

    @Synchronized
    @JvmStatic
    fun stop() {
        h.removeCallbacks(stopper)
        try {
            mp?.let {
                it.stop()
                it.release()
            }
        } catch (_: Exception) {
        }
        mp = null
        try {
            val c = ctx
            if (c != null && prev >= 0) {
                (c.getSystemService(Context.AUDIO_SERVICE) as AudioManager)
                    .setStreamVolume(AudioManager.STREAM_ALARM, prev, 0)
            }
        } catch (_: Exception) {
        }
        prev = -1
    }
}
