package uz.sanalar.app

import android.content.Context
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseOptions
import com.google.firebase.appcheck.FirebaseAppCheck
import com.google.firebase.appcheck.playintegrity.PlayIntegrityAppCheckProviderFactory

/** Firebase App Check (Play Integrity). Ilova Firestore'ga REST orqali ulanadi, shuning uchun faqat token olinadi. */
object AppCheck {
    private var ready = false

    @Synchronized
    private fun init(c: Context, appId: String, apiKey: String, projectId: String) {
        if (ready) return
        if (FirebaseApp.getApps(c).isEmpty()) {
            // App ID ko'rinishi: 1:<loyiha raqami>:android:<xesh>
            val parts = appId.split(":")
            if (parts.size < 4 || parts[1].isBlank()) {
                Store.log(IllegalArgumentException("Noto'g'ri Firebase appId formati"))
                return
            }
            val options = FirebaseOptions.Builder()
                .setApplicationId(appId)
                .setApiKey(apiKey)
                .setProjectId(projectId)
                .setGcmSenderId(parts[1])
                .build()
            FirebaseApp.initializeApp(c.applicationContext, options)
        }
        FirebaseAppCheck.getInstance()
            .installAppCheckProviderFactory(PlayIntegrityAppCheckProviderFactory.getInstance())
        ready = true
    }

    /** Token olinmasa null qaytadi: so'rov sarlavhasiz ketadi. */
    fun token(c: Context, appId: String, apiKey: String, projectId: String, done: (String?) -> Unit) {
        try {
            init(c, appId, apiKey, projectId)
            FirebaseAppCheck.getInstance().getAppCheckToken(false).addOnCompleteListener { t ->
                if (!t.isSuccessful) t.exception?.let { Store.log(it) }
                done(if (t.isSuccessful) t.result?.token else null)
            }
        } catch (e: Throwable) {
            Store.log(e)
            done(null)
        }
    }
}
