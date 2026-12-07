package uz.sanalar.app

import android.accounts.Account
import android.accounts.AccountManager
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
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
    private var interactive = false

    @JvmStatic
    fun authorize(a: Activity, inter: Boolean) {
        interactive = inter
        try {
            val sc = listOf(
                Scope("https://www.googleapis.com/auth/drive.appdata"),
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
                    } catch (_: Throwable) {
                        done(a, false, "", "Google oynasini ochib bo‘lmadi")
                    }
                }
                .addOnFailureListener { e ->
                    val m = e.message ?: ""
                    done(a, false, "", "Google xatosi [${e.javaClass.simpleName}]: $m APK: ${fp(a)}")
                }
        } catch (_: Throwable) {
            done(a, false, "", "Google xizmati topilmadi (Play Services kerak)")
        }
    }

    @JvmStatic
    @Suppress("DEPRECATION")
    fun pick(a: Activity) {
        var i: Intent? = null
        try {
            val bc = Class.forName("com.google.android.gms.common.AccountPicker\$AccountChooserOptions\$Builder")
            val b = bc.getConstructor().newInstance()
            bc.getMethod("setAllowableAccountsTypes", List::class.java).invoke(b, listOf("com.google"))
            bc.getMethod("setAlwaysShowAccountPicker", Boolean::class.javaPrimitiveType).invoke(b, true)
            val opts = bc.getMethod("build").invoke(b)
            val oc = Class.forName("com.google.android.gms.common.AccountPicker\$AccountChooserOptions")
            val ap = Class.forName("com.google.android.gms.common.AccountPicker")
            i = ap.getMethod("newChooseAccountIntent", oc).invoke(null, opts) as? Intent
        } catch (_: Throwable) {
            i = null
        }
        try {
            if (i == null) {
                i = AccountManager.newChooseAccountIntent(null, null, arrayOf("com.google"), null, null, null, null)
            }
            a.startActivityForResult(i, REQ_PICK)
        } catch (_: Throwable) {
            done(a, false, "", "Akkaunt tanlash oynasini ochib bo‘lmadi")
        }
    }

    @JvmStatic
    fun onPick(a: Activity, resultCode: Int, data: Intent?) {
        val name = if (resultCode == Activity.RESULT_OK && data != null) {
            data.getStringExtra(AccountManager.KEY_ACCOUNT_NAME)
        } else null
        if (name.isNullOrEmpty()) {
            done(a, false, "", "Akkaunt tanlanmadi")
            return
        }
        a.getSharedPreferences("gauth", 0).edit().putString("acc", name).apply()
        authorize(a, true)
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
            val d = MessageDigest.getInstance("SHA-1").digest(sg!![0].toByteArray())
            val sb = StringBuilder()
            for (i in d.indices) {
                if (i > 0) sb.append(' ')
                sb.append(String.format("%02X", d[i].toInt() and 0xff))
            }
            "$pkg $sb"
        } catch (_: Throwable) {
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
                done(a, false, "", "Kirish bekor qilindi ($info) APK: ${fp(a)}")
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
        a.runOnUiThread {
            (a as? MainActivity)?.emitEvent(
                "gTok",
                mapOf("ok" to ok, "token" to token, "expiresSec" to 3000, "err" to err)
            )
        }
    }
}
