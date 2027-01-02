package uz.sanalar.app

import android.accounts.Account
import android.accounts.AccountManager
import android.app.Activity
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.util.Log
import android.os.Build
import com.google.android.gms.auth.api.signin.GoogleSignIn
import com.google.android.gms.auth.api.signin.GoogleSignInOptions
import com.google.android.gms.auth.api.identity.AuthorizationRequest
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.common.api.Scope
import java.security.MessageDigest

/**
 * Google bilan kirish (Android'ning o'z Google Authorization oynasi orqali).
 * Natija Flutter MethodChannel orqali `gTok` eventiga qaytadi.
 */
object GAuth {
    const val REQ = 9101
    const val REQ_PICK = 9102
    const val REQ_SYSTEM_PICK = 9103
    private var interactive = false
    private var pickPending = false
    private var prevAcc = ""

    private fun isDebug(a: Activity): Boolean =
        (a.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0

    @JvmStatic
    fun authorize(a: Activity, inter: Boolean) {
        interactive = inter
        try {
            val sc = listOf(
                Scope("https://www.googleapis.com/auth/userinfo.email")
            )
            val rb = AuthorizationRequest.builder().setRequestedScopes(sc)
            val acc = a.getSharedPreferences("gauth", 0).getString("acc", "")
            if (!acc.isNullOrEmpty()) rb.setAccount(Account(acc, "com.google"))
            Identity.getAuthorizationClient(a).authorize(rb.build())
                .addOnSuccessListener { r ->
                    try {
                        if (r.hasResolution()) {
                            if (!interactive) {
                                done(a, false, "", "NEEDUI")
                                return@addOnSuccessListener
                            }
                            val pi = r.pendingIntent
                            if (pi != null) {
                                a.startIntentSenderForResult(pi.intentSender, REQ, null, 0, 0, 0)
                            } else {
                                done(a, false, "", "Google oynasini ochib bo‘lmadi")
                            }
                        } else {
                            val t = r.accessToken
                            if (t.isNullOrEmpty()) done(a, false, "", "Google token bermadi")
                            else done(a, true, t, "")
                        }
                    } catch (e: Exception) {
                        Store.log(e)
                        done(a, false, "", "Google oynasini ochib bo‘lmadi")
                    }
                }
                .addOnFailureListener { e ->
                    val m = e.message ?: ""
                    if (isDebug(a)) Log.e("MadeenaGAuth", "authorize failed [${e.javaClass.simpleName}]: $m APK: ${fp(a)}", e)
                    val msg = if (isDebug(a)) "Google xatosi [${e.javaClass.simpleName}]: $m APK: ${fp(a)}" else "Google bilan ulanib bo‘lmadi. Qayta urinib ko‘ring."
                    done(a, false, "", msg)
                }
        } catch (e: Exception) {
            Store.log(e)
            done(a, false, "", "Google xizmati topilmadi (Play Services kerak)")
        }
    }

    /**
     * Akkaunt tanlash: Google'ning o'z oynasi (rasm, ism va email bilan), keyin ruxsat so'raladi.
     * Oldin signOut qilinadi, aks holda oxirgi akkaunt jimgina qaytadi.
     * Oyna ishlamasa, Android'ning tizim ro'yxati ochiladi.
     */
    @JvmStatic
    fun pick(a: Activity) {
        val sp = a.getSharedPreferences("gauth", 0)
        prevAcc = sp.getString("acc", "") ?: ""
        pickPending = true
        try {
            val options = GoogleSignInOptions.Builder(GoogleSignInOptions.DEFAULT_SIGN_IN)
                .requestEmail()
                .build()
            val client = GoogleSignIn.getClient(a, options)
            client.signOut().addOnCompleteListener {
                try {
                    a.startActivityForResult(client.signInIntent, REQ_PICK)
                } catch (e: Exception) {
                    Store.log(e)
                    systemPick(a)
                }
            }
        } catch (e: Exception) {
            Store.log(e)
            systemPick(a)
        }
    }

    private fun systemPick(a: Activity) {
        try {
            @Suppress("DEPRECATION")
            val i = AccountManager.newChooseAccountIntent(
                null, null, arrayOf("com.google"), true, null, null, null, null
            )
            a.startActivityForResult(i, REQ_SYSTEM_PICK)
        } catch (e: Exception) {
            Store.log(e)
            a.getSharedPreferences("gauth", 0).edit().remove("acc").apply()
            authorize(a, true)
        }
    }

    @JvmStatic
    fun onPickResult(a: Activity, resultCode: Int, data: Intent?) {
        try {
            val email = GoogleSignIn.getSignedInAccountFromIntent(data)
                .getResult(ApiException::class.java).email
            if (email.isNullOrEmpty()) systemPick(a) else use(a, email)
        } catch (e: ApiException) {
            // 12501: foydalanuvchi bekor qildi
            if (e.statusCode == 12501) done(a, false, "", "Akkaunt tanlash bekor qilindi")
            else systemPick(a)
        } catch (e: Exception) {
            Store.log(e)
            systemPick(a)
        }
    }

    @JvmStatic
    fun onSystemPickResult(a: Activity, resultCode: Int, data: Intent?) {
        val name = if (resultCode == Activity.RESULT_OK) data?.getStringExtra(AccountManager.KEY_ACCOUNT_NAME) else null
        if (name.isNullOrEmpty()) done(a, false, "", "Akkaunt tanlash bekor qilindi")
        else use(a, name)
    }

    private fun use(a: Activity, email: String) {
        a.getSharedPreferences("gauth", 0).edit().putString("acc", email).apply()
        authorize(a, true)
    }

    /** Chiqishda saqlangan akkauntni unutadi. */
    @JvmStatic
    fun forget(a: Activity) {
        a.getSharedPreferences("gauth", 0).edit().remove("acc").apply()
    }

    /** Tanlangan akkaunt emailini saqlaydi (keyingi jim kirishlar shu akkaunt bilan). */
    @JvmStatic
    fun setAcc(a: Activity, email: String?) {
        if (email.isNullOrEmpty()) return
        a.getSharedPreferences("gauth", 0).edit().putString("acc", email).apply()
    }

    @JvmStatic
    @Suppress("DEPRECATION")
    fun fp(a: Activity): String {
        return try {
            val pkg = a.packageName
            val pm = a.packageManager
            val sg = if (Build.VERSION.SDK_INT >= 28) {
                pm.getPackageInfo(pkg, PackageManager.GET_SIGNING_CERTIFICATES).signingInfo?.apkContentsSigners
            } else {
                pm.getPackageInfo(pkg, PackageManager.GET_SIGNATURES).signatures
            }
            val certBytes = sg?.firstOrNull()?.toByteArray() ?: return "fp xato"
            val d = MessageDigest.getInstance("SHA-1").digest(certBytes)
            val sb = StringBuilder()
            for (i in d.indices) {
                if (i > 0) sb.append(' ')
                sb.append(String.format("%02X", d[i].toInt() and 0xff))
            }
            "$pkg $sb"
        } catch (e: Exception) {
            Store.log(e)
            "fp xato"
        }
    }

    @JvmStatic
    fun onResult(a: Activity, resultCode: Int, data: Intent?) {
        try {
            if (resultCode != Activity.RESULT_OK || data == null) {
                var info = "kod: $resultCode, data: ${if (data == null) "yoq" else "bor"}"
                if (data != null) {
                    try {
                        Identity.getAuthorizationClient(a).getAuthorizationResultFromIntent(data)
                    } catch (ae: ApiException) {
                        info += ", status: ${ae.statusCode} ${ae.message}"
                    } catch (t2: Throwable) {
                        info += ", ${t2.javaClass.simpleName} ${t2.message}"
                    }
                }
                if (isDebug(a)) Log.e("MadeenaGAuth", "onResult canceled ($info) APK: ${fp(a)}")
                val msg = if (isDebug(a)) "Kirish bekor qilindi ($info) APK: ${fp(a)}" else "Google kirish bekor qilindi"
                done(a, false, "", msg)
                return
            }
            val r = Identity.getAuthorizationClient(a).getAuthorizationResultFromIntent(data)
            val t = r.accessToken
            if (t.isNullOrEmpty()) done(a, false, "", "Google token bermadi")
            else done(a, true, t, "")
        } catch (t: Throwable) {
            done(a, false, "", "Google xatosi: ${t.message}")
        }
    }

    private fun done(a: Activity, ok: Boolean, token: String, err: String) {
        if (pickPending) {
            pickPending = false
            if (!ok && prevAcc.isNotEmpty()) {
                // Bekor qilinsa yoki xato bo'lsa, avvalgi akkaunt qaytariladi
                a.getSharedPreferences("gauth", 0).edit().putString("acc", prevAcc).apply()
            }
        }
        a.runOnUiThread {
            (a as? MainActivity)?.emitEvent(
                "gTok",
                mapOf("ok" to ok, "token" to token, "expiresSec" to 3000, "err" to err)
            )
        }
    }
}
