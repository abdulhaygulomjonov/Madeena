# Google Play: ruxsatlar deklaratsiyasi uchun tayyor matnlar

Play Console → "Ilova mazmuni" bo'limidagi formalarga ko'chirish uchun. Matnlar `AndroidManifest.xml` va
`PRIVACY_POLICY.md` ga mos. Manifest o'zgarsa, shu fayl ham yangilanadi.

## 1. AccessibilityService (`BIND_ACCESSIBILITY_SERVICE`)
**Maqsad (qisqa):** boshqa ilovalar ustida suzuvchi "yordamchi tugma"ni ko'rsatish va uning tez amallarini bajarish.
**To'liq tavsif:** Foydalanuvchi yordamchi tugmani o'zi yoqadi. Xizmat faqat oyna almashganini sezadi, tugmani
yashirish/ko'rsatish uchun. Foydalanuvchi sozlamalarda "Zikr rejimi"ni yoqsa, xizmat faqat "Ovozni oshirish" tugmasi (`flagRequestFilterKeyEvents`) 3 marta tez bosilganini sanaydi va zikr sanash oynasini ochadi; boshqa tugmalar o'qilmaydi. Ekrandagi matn o'qilmaydi, parollar va kiritilgan ma'lumotlar yig'ilmaydi, hech qayerga
yuborilmaydi. Xizmat o'chirilsa, ilova to'liq ishlaydi (faqat yordamchi tugma yo'q bo'ladi).
**Foydalanuvchiga ko'rsatiladigan rozilik:** Sozlamalar → "Yordamchi tugma" yoqilganda dialog chiqadi (`settings_screen.dart`, `_toggleAssist`, `_toggleZikrVol`).
**Demo video (talab qilinadi):** 30–60 soniya: sozlamalarda yoqish → rozilik dialogi → tizim sozlamalarida xizmatni yoqish →
tugma boshqa ilova ustida chiqishi → amal → o'chirish.

## 2. SYSTEM_ALERT_WINDOW (boshqa ilovalar ustida ko'rsatish)
Faqat yordamchi tugma va fokus taymeri uchun. Foydalanuvchi tizim sozlamasida o'zi beradi. Rad etilsa, ilova ichidagi funksiyalar ishlayveradi.

## 3. SCHEDULE_EXACT_ALARM
Namoz vaqti va foydalanuvchi belgilagan vazifa/sana eslatmalari belgilangan daqiqada chiqishi uchun. Asosiy funksiya: eslatma (alarm/taqvim toifasi).

## 4. FOREGROUND_SERVICE_SPECIAL_USE
Doimiy namoz vaqti bildirishnomasi va fokus taymeri. `specialUse` izohi (Play Console'da): "Foydalanuvchi yoqqan jonli
namoz vaqti bildirishnomasi va fokus sessiyasi taymeri; sessiya yoki funksiya o'chirilganda xizmat to'xtaydi."

## 5. POST_PROMOTED_NOTIFICATIONS, RECEIVE_BOOT_COMPLETED, WAKE_LOCK
Jonli bildirishnoma va eslatmalarni telefon qayta yoqilgandan keyin tiklash. Boshqa maqsadda ishlatilmaydi.

## 6. Ma'lumotlar xavfsizligi formasi (Data safety)
- Mehmon rejimi: akkauntsiz to'liq ishlaydi, ma'lumotlar faqat telefonda qoladi.
- Yig'iladi (ixtiyoriy, Google bilan kirganda): Google akkaunt emaili, foydalanuvchi ID (`uid`) va ismi, foydalanuvchi yaratgan kontent (vazifalar, jadvallar, kun jadvali, eslatmalar, fokus/zikr sanagichlari).
- Qayerga:
  - Cloud Firestore (`users/{uid}/...`): faqat egasi o'qiy oladigan va yoza oladigan himoyalangan hujjatlar (sinxron va boshqa qurilmada tiklash uchun).
  - Profil rasmi va telefon sozlamalari ham shu Firestore bo'limida saqlanadi. Google Drive ishlatilmaydi.
- Firebase'ga yoziladi: promo kod ishlatilganda email va foydalanuvchi ID; xatolik hisobotlari (ilova versiyasi, platforma, xato matni). Formada "Personal info (Email)", "User IDs", "App activity" va "Crash logs" bandlarini belgilang.
- Reklama yoki tahlil SDK yo'q.
- Shifrlash: uzatishda HTTPS (TLS). O'chirish: Sozlamalar → "Akkauntni o'chirish" bulutdagi barcha `users/{uid}/...` ma'lumotlarni, promo emailni va Firebase akkauntini o'chiradi.
- PIN (`tracker-auth`) hech qachon yuborilmaydi (sinxron kalitlari filtri va `firestore.rules` taqiqlaydi).

## 7. allowBackup
Manifestda `android:allowBackup="true"`. Qaror: Firestore sinxroni asosiy zaxira bo'lgani uchun Android avto-zaxirasi
ikki marta nusxa va PIN xeshi boshqa qurilmaga o'tishiga olib kelishi mumkin. PIN Keystore'ga bog'langan (yangi
qurilmada qayta o'rnatiladi), shuning uchun xavf past, lekin `data_extraction_rules.xml` orqali `tracker-auth`
ni zaxiradan chiqarib tashlash tavsiya etiladi. Tekshirilmagan: qurilmada sinab ko'rish kerak.
