package uz.sanalar.app

import android.accounts.Account
import android.content.Context
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequest
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import com.google.android.gms.auth.api.identity.AuthorizationRequest
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.common.api.Scope
import com.google.android.gms.tasks.Tasks
import org.json.JSONObject
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.util.concurrent.TimeUnit

/**
 * Ilova yopiq bo'lsa ham yuborilmagan nusxani Drive'ga jo'natadi.
 * Flutter tayyor paketni "outbox"ga qo'yadi; internet paydo bo'lganda WorkManager shu sinfni ishga tushiradi.
 * Boshqa qurilma yozgan yangiroq nusxa hech qachon bosib yuborilmaydi.
 */
class SyncWorker(context: Context, params: WorkerParameters) : Worker(context, params) {

    override fun doWork(): Result {
        val c = applicationContext
        return try {
            upload(c)
            Result.success()
        } catch (_: Exception) {
            // Internet uzildi yoki Google vaqtincha javob bermadi.
            if (runAttemptCount < MAX_ATTEMPTS) Result.retry() else Result.failure()
        }
    }

    private fun upload(c: Context) {
        val job = synchronized(LOCK) {
            val file = outbox(c)
            val meta = prefs(c)
            if (!file.exists()) {
                null
            } else {
                Job(
                    file.readText(),
                    meta.getString("email", "") ?: "",
                    meta.getLong("su", 0),
                    meta.getLong("u", 0),
                    (meta.getString("mine", "") ?: "").split(',').mapNotNull { it.toLongOrNull() }.toSet()
                )
            }
        } ?: return
        val email = job.email
        val u = job.u
        val account = c.getSharedPreferences("gauth", 0).getString("acc", "") ?: ""
        if (email.isEmpty() || account != email) return

        // Ruxsat oynasi kerak bo'lsa, fonda so'rab bo'lmaydi: ilova ochilganda hal qilinadi.
        val token = silentToken(c, email) ?: return

        val query = URLEncoder.encode("name='$FILE'", "UTF-8")
        val found = JSONObject(http("GET", "$API?spaces=appDataFolder&fields=files(id)&q=$query", token))
        val files = found.optJSONArray("files")
        val id = if (files != null && files.length() > 0) files.getJSONObject(0).getString("id") else null

        if (id != null) {
            val remote = JSONObject(http("GET", "$API/$id?alt=media", token))
            val ru = remote.optLong("u", 0)
            if (ru == u) {
                done(c, u)
                return
            }
            if (ru > job.su && ru !in job.mine) return // boshqa joyda o'zgargan: ilova "ziddiyat"ni ko'rsatadi
            if (!safeToReplace(JSONObject(job.pack), remote)) return
            File(c.noBackupFilesDir, "drive_prewrite.json").writeText(remote.toString())
        }

        val boundary = "tb${System.currentTimeMillis()}"
        val metaJson = if (id == null) """{"name":"$FILE","parents":["appDataFolder"]}""" else "{}"
        val multipart = "--$boundary\r\n" +
            "Content-Type: application/json; charset=UTF-8\r\n\r\n" +
            "$metaJson\r\n" +
            "--$boundary\r\n" +
            "Content-Type: application/json\r\n\r\n" +
            "${job.pack}\r\n" +
            "--$boundary--"
        val url = if (id == null) "$UPLOAD?uploadType=multipart" else "$UPLOAD/$id?uploadType=multipart"
        http(
            if (id == null) "POST" else "PATCH",
            url,
            token,
            multipart.toByteArray(Charsets.UTF_8),
            "multipart/related; boundary=$boundary"
        )
        done(c, u)
    }

    private fun done(c: Context, u: Long) {
        synchronized(LOCK) {
            // Yuborish paytida yangi paket qo'yilgan bo'lsa, uni o'chirmaymiz.
            if (prefs(c).getLong("u", 0) == u) outbox(c).delete()
        }
    }

    private fun silentToken(c: Context, email: String): String? {
        val request = AuthorizationRequest.builder()
            .setRequestedScopes(
                listOf(
                    Scope("https://www.googleapis.com/auth/drive.appdata"),
                    Scope("https://www.googleapis.com/auth/userinfo.email")
                )
            )
            .setAccount(Account(email, "com.google"))
            .build()
        val result = Tasks.await(Identity.getAuthorizationClient(c).authorize(request), 60, TimeUnit.SECONDS)
        if (result.hasResolution()) return null
        return result.accessToken
    }

    private fun http(
        method: String,
        url: String,
        token: String,
        body: ByteArray? = null,
        contentType: String? = null
    ): String {
        val con = URL(url).openConnection() as HttpURLConnection
        try {
            con.connectTimeout = 30_000
            con.readTimeout = 90_000
            // HttpURLConnection PATCH'ni hamma joyda qo'llamaydi: Google'ning override sarlavhasi.
            if (method == "PATCH") {
                con.requestMethod = "POST"
                con.setRequestProperty("X-HTTP-Method-Override", "PATCH")
            } else {
                con.requestMethod = method
            }
            con.setRequestProperty("Authorization", "Bearer $token")
            if (body != null) {
                con.doOutput = true
                con.setRequestProperty("Content-Type", contentType)
                con.setFixedLengthStreamingMode(body.size)
                con.outputStream.use { it.write(body) }
            }
            val code = con.responseCode
            if (code < 200 || code >= 300) throw IOException("Google xatosi $code")
            return con.inputStream.use { it.readBytes().toString(Charsets.UTF_8) }
        } finally {
            con.disconnect()
        }
    }

    /** `_checkWriteSafety` (drive_sync.dart) bilan bir xil himoya. */
    private fun safeToReplace(local: JSONObject, remote: JSONObject): Boolean {
        fun count(p: JSONObject, key: String) = p.optJSONObject("data")?.optJSONArray(key)?.length() ?: 0
        fun tables(p: JSONObject) = p.optJSONObject("data")?.optJSONObject("tb")?.optJSONArray("tables")
        fun rows(p: JSONObject): Int {
            val t = tables(p) ?: return 0
            var sum = 0
            for (i in 0 until t.length()) sum += t.optJSONObject(i)?.optJSONArray("rows")?.length() ?: 0
            return sum
        }
        fun empty(p: JSONObject) =
            (tables(p)?.length() ?: 0) == 0 && count(p, "tasks") == 0 && count(p, "dates") == 0

        if (!empty(remote) && empty(local)) return false
        if ((tables(remote)?.length() ?: 0) > 0) {
            if ((tables(local)?.length() ?: 0) == 0) return false
            val remoteRows = rows(remote)
            if (remoteRows > 20 && rows(local) < remoteRows * 0.5) return false
        }
        return true
    }

    private class Job(val pack: String, val email: String, val su: Long, val u: Long, val mine: Set<Long>)

    companion object {
        private const val API = "https://www.googleapis.com/drive/v3/files"
        private const val UPLOAD = "https://www.googleapis.com/upload/drive/v3/files"
        private const val FILE = "tracker-sync.json"
        private const val WORK = "madeena-drive-upload"
        private const val MAX_ATTEMPTS = 20

        /** Ilova ochiq paytda Flutter o'zi 1 soniyada yuboradi va bu vazifani bekor qiladi. */
        private const val DELAY_SEC = 20L
        private val LOCK = Any()

        private fun prefs(c: Context) = c.getSharedPreferences("bgsync", Context.MODE_PRIVATE)

        /** Android zaxirasiga tushmaydigan papka. */
        private fun outbox(c: Context) = File(c.noBackupFilesDir, "drive_outbox.json")

        fun save(c: Context, pack: String, email: String, su: Long, u: Long, mine: String) {
            val app = c.applicationContext
            synchronized(LOCK) {
                val tmp = File(app.noBackupFilesDir, "drive_outbox.tmp")
                tmp.writeText(pack)
                if (!tmp.renameTo(outbox(app))) throw IOException("outbox yozilmadi")
                prefs(app).edit().putString("email", email).putLong("su", su).putLong("u", u).putString("mine", mine).commit()
            }
            val request = OneTimeWorkRequest.Builder(SyncWorker::class.java)
                .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
                .setInitialDelay(DELAY_SEC, TimeUnit.SECONDS)
                .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 30, TimeUnit.SECONDS)
                .build()
            WorkManager.getInstance(app).enqueueUniqueWork(WORK, ExistingWorkPolicy.REPLACE, request)
        }

        fun cancel(c: Context) {
            val app = c.applicationContext
            WorkManager.getInstance(app).cancelUniqueWork(WORK)
            synchronized(LOCK) { outbox(app).delete() }
        }
    }
}
