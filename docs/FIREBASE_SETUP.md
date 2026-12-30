# Firebase sozlash (loyiha: `madeenam`, paket: `uz.madeena.app`)

Hammasi bepul Spark tarifida. Billing yoqilmaydi.

1. Console → Firestore Database. Baza yo'q bo'lsa "Create database", "Production mode".
2. Console → Authentication → Sign-in method → Google: yoqilgan bo'lsin.
3. Project settings → Your apps → Android `uz.madeena.app`: release kalitining SHA-1 va
   SHA-256 barmoq izlari qo'shilgan bo'lsin.
4. Google Cloud Console → APIs & Services: "Google Drive API" yoqilgan, OAuth Android
   mijozida shu paket va SHA-1 bor, consent screen'da `drive.appdata` va `userinfo.email` bor.
5. Firestore → Rules: `app/firestore.rules` matnini to'liq qo'yib "Publish" bosing.
   **Avval hozirgi qoidalarni nusxalab qo'ying** va main'dagi qoidalarda (masalan push uchun)
   yangi faylda yo'q bo'lim bormi, solishtiring.
6. Indeks yaratish shart emas (bitta maydon bo'yicha so'rovlar).

Kalitlar: `ML_FB_API_KEY` va `ML_FB_PROJECT_ID` uchun kodda standart qiymat bor.

## Bepul kvota (taxminiy hisob, o'lchanmagan)

Spark: kuniga 50 000 o'qish, 20 000 yozish. Bo'sh sikl ~10 o'qish, sikl har 2 daqiqada.
Kuniga 30 daqiqa ochiq ilova ≈ 150–200 o'qish → taxminan 250–300 faol foydalanuvchi.
Birinchi sinxron har yozuvga 1 yozish sarflaydi. Foydalanuvchi ko'paysa, sikl oralig'ini
uzaytirish kerak.

## Qurilmada tekshirish (2 telefon)

1. Mehmon sifatida vazifa, fokus seansi, zikr, jadval qo'shing → Google bilan kiring.
2. Ikkinchi telefonda shu akkauntga kiring: hammasi kelishi kerak.
3. Birida vazifani o'chiring: ikkinchisida ham o'chsin va qaytmasin.
4. Internetni o'chirib ikkalasida zikr sanang, yoqing: sonlar qo'shilsin.
5. Fokus taymeri yurganda sinxron uni to'xtatmasin.
6. Chiqing, boshqa akkauntga kiring: ogohlantirish chiqsin.
7. Sinov akkauntini o'chiring: Console'da `users/{uid}` bo'sh qolsin.
