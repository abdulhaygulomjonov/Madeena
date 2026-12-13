# Push xabarlar (FCM)

## Qanday ishlaydi
- Foydalanuvchi: Sozlamalar → Bildirishnomalar → “Madeena yangiliklari”. Rozilik + Google kirish + Android ruxsati.
- Token: `push_users/{uid}/push_devices/{deviceId}`. Jurnal: `push_messages/{requestId}` (qabul qiluvchilar ro'yxati saqlanmaydi).
- Yuborish: `docs/admin` → “Push xabar” → `listPushRecipients` / `sendPush` (faqat tasdiqlangan admin emaili).
- Bir `requestId` hech qachon ikki marta yuborilmaydi. Funksiya yarmida uzilsa, holat `sending` bo'lib qoladi va qayta yuborilmaydi.
- Android native `firebase-messaging` ishlatiladi; yangi Flutter paketi qo'shilmagan.
- Chiqish, akkaunt almashtirish va o'chirishda push o'chadi (yangi akkauntda qayta yoqiladi).
- Token yangilansa, ilova keyingi ochilganda qayta yozadi.
- Tizim sozlamalaridan “Force stop” qilingan ilovaga Android xabar yetkazmaydi.

## Testlar (deploy qilinmaydi)
    cd app/functions && npm install && npm test
    cd app/firestore-tests && npm install && npm test    # Java 21 kerak
    cd app && flutter test

## Egasi qo'lda bajaradigan ishlar (deploydan oldin)
1. Firebase Console → Project settings: `uz.madeena.app` Android ilovasiga release va debug SHA-1/SHA-256.
2. Cloud Messaging API (V1) yoqilganini tekshirish.
3. Firestore hududini ko'rish; funksiya hududi `us-central1` (`functions/index.js` va `docs/admin/index.html` bir xil bo'lsin).
4. Authentication → Authorized domains: admin panel domeni.
5. Cloud Functions uchun **Blaze** (to'lov kartasi) rejasi shart. FCM bepul; funksiya, Firestore o'qish, Cloud Build va
   Artifact Registry bepul kvotadan oshsa pul olinadi. Byudjet ogohlantirishini qo'ying. Har bir ro'yxat so'rovi va
   yuborish barcha token hujjatlarini o'qiydi.
6. Rozi bo'lsangiz: `cd app/functions && npm install`, keyin `cd .. && firebase deploy --only firestore:rules,functions --project madeenam`
7. `docs/` ni e'lon qilish (admin panel va maxfiylik sahifasi).

`google-services.json` — faqat client sozlamasi (bitta paket). Service-account kaliti kerak emas va repoga qo'yilmaydi.
