# Xavfsizlik holati (SECURITY.md)

## Qilingan choralar
- PIN faqat tuzlangan PBKDF2-HMAC-SHA256 xesh ko‘rinishida saqlanadi; ochiq PIN saqlanmaydi, Drive yoki eksport fayliga (`MigrationService`) yozilmaydi.
- PIN xeshi Android Keystore’dagi chiqarib bo‘lmaydigan HMAC kaliti bilan imzolanadi (`v3` format).
- Xato PIN urinishlari saqlanadi va har 5 ta xatodan keyin kutish ikki baravar oshadi (30 s → 1 soat).
- Google tokeni faqat xotirada turadi, diskka yozilmaydi.
- `BootReceiver` `exported=false`, `usesCleartextTraffic=false`.
- Release build’da (`ApplicationInfo.FLAG_DEBUGGABLE == 0`) `MainActivity`, `CrashActivity` va `GAuth` foydalanuvchiga stack trace va APK SHA-1 barmoq izini ko‘rsatmaydi (faqat `Log.e` orqali logcat’ga yoziladi).
- Promo kodni faqat emaili tasdiqlangan (`email_verified`) akkaunt ishlata oladi.
- `CrashReporter` hisobotdan email, URL parametrlari va `FormatException` manbasini olib tashlaydi.
- `CrashReporter` faqat `kReleaseMode`da fayl yo‘llarisiz va spam cheklovi bilan `crash_reports` kolleksiyasiga yozadi; o‘qish/o‘chirish faqat `isAdmin()`.
- `firestore.rules`: `daloil` va `hadiths` faqat `published == true` bo‘lganda hamma uchun o‘qiladi; yozish va qoralamalarni ko‘rish faqat `isAdmin()`.
- `docs/admin/index.html`: barcha foydalanuvchi matnlari `textContent` bilan chiqariladi (`innerHTML` ishlatilmaydi), 1 MiB hujjat chegarasi tekshiriladi.

- PIN qulfi `LockGate` orqali butun `Navigator` ustida chiziladi: ochiq sahifa va dialoglar ham yopiladi.
- PINni o‘chirish yoki almashtirish uchun joriy PIN talab qilinadi.

## patch.zip oqimi
- `patch.zip` `main` branch'iga to'g'ridan-to'g'ri qo'llanadi (Pull Request va tasdiqsiz). Bu ishni tezlashtirish uchun ataylab shunday qilingan.
- Natijada o'zgarishlar ko'rib chiqilmasdan `main` ga tushadi. Shuning uchun repoga yozish huquqi faqat ishonchli odamlarda bo'lishi va `patch.zip` faqat ishonchli manbadan olinishi kerak.
- `patch.zip` ichidagi `.github/` va `.git/` fayllari qo'llanmaydi.
- Release kaliti va Releases'ga chiqarish faqat `main` branch'ida.

## Ma’lum cheklovlar
- Skrinshot va ekran yozib olishga ruxsat berilgan (`FLAG_SECURE` yo‘q). Oxirgi ilovalardagi ko‘rinish faqat Android 13+ da yashiriladi (`setRecentsScreenshotEnabled(false)`); eski Androidda mazmun ro‘yxatda ko‘rinadi.
- App Check (Play Integrity) kodga qo‘shilgan. Console’da "Enforce" yoqilmaguncha `crash_reports` kunlik limitini tashqaridan to‘ldirish mumkin.
- Akkaunt o‘chirilib qayta ochilsa, promo kodni yana ishlatish mumkin.
- Yulduz balansi qurilmada hisoblanadi, serverda tekshirilmaydi.

## Release kalitini sozlash (bir marta)
```bash
keytool -genkeypair -v -keystore release.jks -alias madeena -keyalg RSA -keysize 2048 -validity 10000
base64 -w0 release.jks   # natijani nusxalang (macOS: base64 -i release.jks)
```
GitHub: Settings → Secrets and variables → Actions → New repository secret:
`RELEASE_KEYSTORE_B64`, `RELEASE_KEYSTORE_PASSWORD`, `RELEASE_KEY_ALIAS`, `RELEASE_KEY_PASSWORD`.

`release.jks` ni hech qachon repoga yuklamang va yangi kalitning SHA-1 ini Google Cloud / Firebase Console’da ro‘yxatdan o‘tkazing.

## Ruxsatlar va Play Store
- `READ_MEDIA_*` va `QUERY_ALL_PACKAGES` ishlatilmaydi (o‘rniga `<queries>` va `file_selector`/`image_picker`).
- `AssistService` (`BIND_ACCESSIBILITY_SERVICE`), `SYSTEM_ALERT_WINDOW`, `FOREGROUND_SERVICE_SPECIAL_USE`, `SCHEDULE_EXACT_ALARM` Play Console’da alohida deklaratsiya va demo video talab qiladi.
- `allowBackup=true` (`backup_rules.xml` va `data_extraction_rules.xml` bilan boshqariladi).
