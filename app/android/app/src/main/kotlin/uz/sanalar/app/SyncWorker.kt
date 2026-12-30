package uz.sanalar.app

import android.content.Context
import android.util.Log
import androidx.work.Worker
import androidx.work.WorkerParameters

/**
 * Ilova yopiq paytdagi fon yuborish.
 *
 * 2026-12: Asosiy sinxron Firestore'ga o'tkazildi.
 * Eski Drive appDataFolder yuklash o'chirildi (drive.appdata ruxsati endi kerak emas).
 * Drive'dagi mavjud fayllar o'chirilmaydi — faqat yangi yozish to'xtatildi.
 *
 * Hozirgi xulq: hech narsa yubormaydi, success qaytaradi.
 * Haqiqiy sinxron CloudSyncService (Flutter) orqali ilova ochilganda / internet qaytganda bajariladi.
 * Kelajakda Firestore outbox flush native tomonga qo'shilishi mumkin.
 */
class SyncWorker(context: Context, params: WorkerParameters) : Worker(context, params) {

    override fun doWork(): Result {
        // Drive yo'li to'liq o'chirilgan. Fon yuklash endi bajarilmaydi.
        Log.i(TAG, "SyncWorker: Drive background upload retired. Firestore sync runs in-app.")
        return Result.success()
    }

    companion object {
        private const val TAG = "MadeenaSync"
        // Eski konstantalar (boshqa joylardan murojaat bo'lsa xato bermasligi uchun saqlanadi)
        const val FILE = "tracker-sync.json"
        private const val MAX_ATTEMPTS = 5
    }
}
