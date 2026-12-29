# Madeena — Offline-First + Cloud Sync Arxitektura Hujjati

**Qaror:** **C variant** — Mehmon rejimi (akkauntsiz to'liq funksionallik) + ixtiyoriy Google akkaunt. Mehmon keyinchalik Google akkaunt bog'lasa, telefondagi ma'lumotlari yo'qolmaydi va boshqa telefonda tiklanadi.

---

## 1. Asosiy oqim: Lokal baza asosiy manba + Outbox

```
[UI / Ekran]
     │
     ▼
[1. Lokal baza (UnifiedStore / SharedPreferences)]  ← asosiy haqiqat manbai (instant, offline-safe)
     │
     ▼
[2. SyncOutbox (sync_outbox.json, atomik .tmp → rename)]  ← idempotent opId, sequence, backoff
     │
     ├── Offline / Mehmon → navbatda xavfsiz turadi, bezovta qilmaydi
     └── Online + Google ulangan
              │
              ▼
       [3. CloudSyncService.flushNow()] → [FirestoreSyncClient REST v1]
              │
              ▼
       [Cloud Firestore: users/{uid}/{collection}/{docId}]
```

- Ilova hech qachon tarmoqni kutib qotib qolmaydi.
- Har o'zgarish avval lokalga yoziladi, keyin `SyncOutbox` ga noyob `opId` bilan qo'shiladi.
- `upsert` / `delete` operatsiyalari bir xil `(collection, docId)` uchun siqiladi (kamroq yozuv, kvota tejaladi).
- `counterDelta` (`zikr`, `yulduz`, `fokus`) HECH QACHON siqilmaydi: har oshirish alohida `opId` bilan yuboriladi.
- Qayta urinish: eksponensial backoff (`5s → 15s → 30s → 60s → 120s → 300s`). Internet qaytishi bilan backoff tozalanadi.

---

## 2. Cloud Firestore sxemasi, 1 MiB limiti va bepul kvota

Har bir foydalanuvchi ma'lumoti alohida hujjatda saqlanadi:

`users/{uid}/{collection}/{docId}`

| Kolleksiya | Nima saqlanadi | Taxminiy hujjat hajmi |
|---|---|---|
| `tasks` | Har bir vazifa alohida | 0.4–2 KiB |
| `tables` | Har bir jadval alohida (katta jadvallar >700 KiB bo'lsa bo'laklanadi) | 2–200 KiB |
| `dates` | Har bir muhim sana | 0.3–1 KiB |
| `timeline` | `home-timeline` (standart 5 namozdan tashqari) | 2–15 KiB |
| `blocks` | Kunlik bloklar va amallar | 0.5–5 KiB |
| `memos` | `nd-memos` eslatmalar | 1–20 KiB |
| `counters` | `zikr_total`, `focus_stars`, `focus_mins` (delta + `ops` xaritasi) | 0.5–10 KiB |
| `prefs` | `nd-v1`, `nd-shop`, `tracker-prefs`, profil ismi, `zk-list` | 1–50 KiB |
| `meta` | `schemaVersion`, `lastDeviceId`, migratsiya belgisi | <1 KiB |

**Majburiy maydonlar (har bir hujjatda):**
- `id`: hujjat identifikatori (string)
- `updatedAt`: server `REQUEST_TIME` timestamp (qurilma soatiga ishonilmaydi!)
- `deletedAt`: tombstone timestamp yoki `null`
- `deviceId`: qurilmaning tasodifiy identifikatori
- `schemaVersion`: `1` (int)
- `lastOpId`: oxirgi operatsiya identifikatori
- `payload`: asosiy ma'lumot xaritasi

**1 MiB limiti himoyasi:**
- Firestore bitta hujjat uchun qat'iy **1 MiB** limit qo'yadi.
- `FirestoreSyncClient.maxDocBytes = 900 * 1024` (900 KiB xavfsiz chegara) — oshib ketsa yuborishdan oldin rad etiladi.
- Katta jadvallar kelajakda `tables/{tableId}/rows/{rowChunk}` ga bo'linishi mumkin.

**Spark (bepul) kvota hisobi** ([cloud.google.com/firestore/pricing](https://cloud.google.com/firestore/pricing)):
- Saqlash: **1 GiB** bepul → ~50–150 KiB/foydalanuvchi bo'lsa, **7,000–20,000 foydalanuvchi** sig'adi.
- O'qish: **50,000 / kun** bepul → delta sinxron (`updatedAt > lastSync`) bilan har foydalanuvchi kuniga o'rtacha 5–15 read sarflaydi (**~3,000–10,000 DAU**).
- Yozish: **20,000 / kun** bepul → outbox siqish + debounce bilan kuniga 5–20 write/foydalanuvchi (**~1,000–4,000 DAU**).
- O'chirish: **20,000 / kun** bepul.
- Outbound: **10 GiB / oy** bepul.

---

## 3. Konflikt hal qilish va sanagichlar (qurilma soatiga ishonmasdan)

1. **Yozuvlar:** oxirgi kelishilgan holat (`shadow`) asos qilib uch tomonlama birlashtiriladi.
   Faqat bir tomon o'zgartirgan maydon o'sha tomondan olinadi.
2. **O'chirish:** `deletedAt` tombstone ustun; o'chirilgan element qaytmaydi.
3. **Zikr:** har qurilma `counters/zk_<deviceId>`ga o'z hissasini yozadi, jami = yig'indi.
   Yulduz sarfi va bonus (`nd-shop`) birlashtirishda qo'shiladi.
4. **Birinchi bog'lash (4 holat):**
   - Telefon bo'sh + Bulut bo'sh → hech narsa qilmaydi (`synced`).
   - Telefon to'la + Bulut bo'sh → telefondagi ma'lumot bulutga yuboriladi.
   - Telefon bo'sh + Bulut to'la → bulutdagini telefonga tiklaydi.
   - Telefon to'la + Bulut to'la → **foydalanuvchidan so'raydi**: **Birlashtirish** / **Telefondagi** / **Bulutdagi**. Almashtirishdan oldin HAR DOIM lokal `prelocal_*.json` zaxira olinadi.

---

## 4. Firebase Auth REST vs Rasmiy SDK

| Mezon | Hozirgi REST v1 (`promo_service.dart` + `GAuth.kt`) | Rasmiy SDK (`firebase_auth` + `cloud_firestore` + `google_sign_in`) |
|---|---|---|
| APK hajmi | Juda yengil (+0 MB native Firebase SDK) | +8–15 MB |
| `pubspec.lock` & CI barqarorligi | Yangi dependency kerak emas, hozirgi Flutter 3.35.7 CI da darhol yig'iladi | Gradle/BOM/minSdk/AGP versiya konfliktlari xavfi bor |
| Offline kesh | O'zimizning `UnifiedStore` + `SyncOutbox` to'liq nazoratimizda | Firestore SDK ichki SQLite keshi bor (lekin Madeena'ning `UnifiedStore` i bilan ikki barobar saqlash bo'ladi) |
| Real-time stream (`snapshots()`) | Polling / kick + lifecycle (REST orqali) | Avtomatik WebSocket/gRPC real-time stream |
| Token yangilash | `GAuth.kt` + `signInWithIdp` (1 soatlik `idToken`) | SDK avtomatik boshqaradi |

**Tavsiya (Madeena uchun):** Hozirgi bosqichda **REST v1** da qolish eng to'g'ri va xavfsiz qaror — nol dependency konflikti, kichik APK, to'liq nazorat qilinadigan `SyncOutbox`. Foydalanuvchilar soni >5,000 DAU ga yetganda yoki real-time hamkorlik (umumiy jadval) kerak bo'lganda `firebase_core` + `cloud_firestore` ga bosqichma-bosqich o'tiladi (shuning uchun transport `CloudSyncTransport` interfeysi ortiga ajratilgan).

---

## 5. Fayllar (avatar, rasmlar) va Firebase Storage narxi

Rasmiy Firebase hujjatlariga ko'ra ([firebase.google.com/pricing](https://firebase.google.com/pricing), 2024-yil sentyabrdan beri):
- Yangi **`*.firebasestorage.app`** Cloud Storage bucket'larini yaratish uchun **Blaze (to'lov kartasi ulangan)** tarif **majburiy**.
- Spark (bepul) tarifida **Cloud Storage for Firebase mavjud emas** (`Not applicable`).

**Madeena uchun yechim:**
- **Hozir:** avatar rasmi siqilgan holda (`<=128–256px` JPEG/WebP, odatda 15–40 KiB) **Google Drive `appDataFolder`** zaxirasida (`x.avatar`) saqlanadi — butunlay bepul!
- Kelajakda foydalanuvchi rasmlari ko'paysa, Cloudflare R2 (10 GB/oy bepul) yoki Firebase Storage (Blaze, 5 GB bepul quota) ulanadi.

---

## 6. Drive zaxirasi va Firestore sinxroni bir-biriga xalaqit bermasligi

- **Firestore (`users/{uid}/...`)**: asosiy, yozuv-darajasidagi tezkor sinxron va boshqa qurilmada tiklash.
- **Google Drive (`appDataFolder/tracker-sync.json`)**: qo'shimcha **zaxira (snapshot backup)** va avatar faylini saqlash joyi.
- **Xalaqit bermaslik qoidalari:**
  1. Ikkalasi alohida holat kalitlaridan foydalanadi: Drive (`g-su`, `g-xh`, `g-d`), Firestore (`sync-last-at`, `sync-migrated-v1`, `sync_outbox.json`).
  2. Drive'dan tiklash/birlashtirishda har doim `prelocal_*.json` lokal zaxira olinadi.
  3. `SyncDataProbe.hasUserData` ikkala qatlam uchun **yagona** "telefon bo'shmi?" tekshiruvidir.
  4. `tracker-auth` (PIN xeshi) **hech qachon** na Firestore'ga, na Drive'ga yuborilmaydi.

---

## 7. Firebase Console'da siz bajaradigan ishlar (qadam-baqadam)

1. **Firebase Console → Project `madeenam` → Firestore Database → Rules**:
   - `app/firestore.rules` faylini ko'chirib qo'ying va **Publish** bosing.
2. **Firestore Database → Indexes**:
   - Hozirgi so'rovlar bitta `updatedAt` maydon bo'yicha (`orderBy` + `GREATER_THAN`) — alohida composite index talab qilinmaydi.
3. **Authentication → Sign-in method**:
   - **Google** yoqilganligini tekshiring.
   - Android SHA-1 barmoq izini (debug hamda release keystore) **Project Settings → Your apps → Android** ga qo'shing.
4. **Google Cloud Console → APIs & Services → Credentials**:
   - `ML_FB_API_KEY` uchun **Identity Toolkit API**, **Token Service API**, **Cloud Firestore API** yoqilganligini tekshiring.
5. **Emulator'da qoidalar testi** (kompyuteringizda Firebase CLI bo'lsa):
   ```bash
   cd app/test/firestore_rules
   npm install
   firebase emulators:exec --only firestore "npm test"
   ```
6. **Birinchi marta GitHub Actions'da tekshirish**:
   - `patch.zip` ni repoga yuklab `Apply patch` workflow'ini ishlating.
   - `Build APK from app.zip` workflow'ida `flutter analyze --no-fatal-infos` va `flutter test` yashil o'tishini tasdiqlang.
