# Sync tuzatishlari (Dart SDKsiz tayyorlangan: kompilyatsiya va test QILINMAGAN)

1. Sinxron paytida bosilgan zikr ustidan yozilmaydi (account_sync.dart).
2. Birinchi sinxronda kutilayotgan zikr ikki marta qo'shilmaydi.
3. Yozishdan keyin zikr holati darhol saqlanadi (yuborishda uzilsa takror qo'shilmaydi).
4. Holat fayli yo'qolsa, reset o'tgan akkauntda qurilma hissasi o'chmaydi.
5. firestore.rules: eski APKning expireAt'siz o'chirishlari rad etilmaydi.

Avval Rules deploy qiling, keyin APK tarqating.
