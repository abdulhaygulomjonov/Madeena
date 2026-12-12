# Xavfsizlik holati (SECURITY.md)

## Qilingan choralar
- PIN faqat tuzlangan PBKDF2-HMAC-SHA256 xesh ko'rinishida saqlanadi; ochiq PIN saqlanmaydi, Drive/zaxira faylga yozilmaydi.
- PIN xeshi qo'shimcha ravishda Android Keystore'dagi chiqarib bo'lmaydigan HMAC kaliti bilan imzolanadi (`v3` format). Kalit qurilmadan chiqmaydi va zaxiraga tushmaydi, shuning uchun zaxiradan olingan xeshni boshqa joyda tanlab topib bo'lmaydi. Eski PIN (ochiq yoki `v2`) birinchi muvaffaqiyatli kirishda avtomatik `v3` ga o'tadi. Keystore ishlamasa, `v2` ga qaytiladi (PIN baribir ishlaydi).
- Zaxiradan yangi telefonga tiklanganda Keystore kaliti bo'lmaydi: eski PIN o'rniga yangi PIN o'rnatish so'raladi. Keystore vaqtincha xato bersa (kalit holati noma'lum), PIN hech qachon o'chirilmaydi va qulf saqlanadi.
- Xato PIN urinishlari saqlanadi (ilovani qayta ochish bilan nolga tushmaydi). Har 5 ta xatodan keyin kutish ikki baravar oshadi: 30 s, 60 s, 2 min ... eng ko'pi 1 soat.
- Google tokeni faqat xotirada turadi, diskka yozilmaydi.
- `BootReceiver` endi `exported=false` (faqat tizim xabarlari yetkaziladi).
- `usesCleartextTraffic=false`: oddiy HTTP taqiqlangan.
- Release imzosi CI secrets orqali beriladi (quyida).

## Release kalitini sozlash (bir marta)
```bash
keytool -genkeypair -v -keystore release.jks -alias madeena -keyalg RSA -keysize 2048 -validity 10000
base64 -w0 release.jks   # natijani nusxalang (macOS: base64 -i release.jks)
```
GitHub: Settings → Secrets and variables → Actions → New repository secret:
`RELEASE_KEYSTORE_B64`, `RELEASE_KEYSTORE_PASSWORD`, `RELEASE_KEY_ALIAS`, `RELEASE_KEY_PASSWORD`.

Diqqat: imzo kaliti o'zgarsa, eski imzolangan ilova ustiga o'rnatib bo'lmaydi (avval o'chirish kerak) va
Google bilan kirish ishlashi uchun yangi kalitning SHA-1 ini Google Cloud / Firebase da ro'yxatdan o'tkazish kerak.
`release.jks` ni hech qachon repoga yuklamang va yo'qotmang.

## Ma'lum cheklovlar (hal qilinmagan)
- Root qilingan qurilmada Keystore kalitidan foydalanuvchi ilovasi nomidan imzo olish mumkin; bu Android modelining chegarasi.
- `allowBackup=true`: Android avtomatik zaxirasi ishlatilmoqda (Android 9+ da qurilma qulfi bilan shifrlanadi). Zaxiradan chiqarish ma'lumotlarni tiklash uchun kerak bo'lgani sababli o'chirilmadi.
- Firebase API kaliti (`promo_service.dart`) maxfiy emas, lekin Google Cloud Console da faqat kerakli API va Android ilova imzosi bilan cheklang, `firestore.rules` (repoda) Firebase Console'ga deploy qilinishi kerak.
- Ruxsatlar kodda haqiqatan ishlatiladi (tekshirilgan): `<queries>` va `queryIntentActivities` yordamchi tugmadagi ilovalar ro'yxati va ularni ochish uchun; `SYSTEM_ALERT_WINDOW` suzuvchi tugma uchun; accessibility xizmati yordamchi tugma uchun; `SET_WALLPAPER` va `READ_MEDIA_*` fon rasmini tanlash/o'rnatish uchun. Google ruxsat doirasi minimal: `drive.appdata` va `userinfo.email`. Play Store ga yuborishda har biriga asoslash yozish kerak.
- PIN blokirovkasi qurilma soatiga bog'liq: soatni qo'lda surish bilan kutishni qisqartirish mumkin, lekin har 5 urinish uchun bitta surish kerak (4 xonali PIN uchun ~2000 marta).
