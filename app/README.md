# Madeena (Flutter + Kotlin)

- **Application ID:** `uz.madeena.app` (sinov suffiksi olib tashlangan)
- **Native Kotlin paket:** `uz.sanalar.app`
- **Shriftlar:** `assets/fonts/` ichida tayyor turadi (OFL litsenziyasi yonida), build paytida yuklab olinmaydi.
- **Flutter:** 3.35.7. Bog'liqliklarni qulflash: Actions → "Lock dependencies" (bir marta).

## Build
```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
RELEASE_KEYSTORE_PATH=... RELEASE_KEYSTORE_PASSWORD=... RELEASE_KEY_ALIAS=... RELEASE_KEY_PASSWORD=... \
  flutter build apk --release
```
Release kalit berilmasa build to'xtaydi. Faqat sinov uchun: `ALLOW_DEBUG_SIGNING=true`.

## Ma'lumotlarni tiklash
Google Drive (`appDataFolder`) orqali: Sozlamalar → Google bilan kirish → tiklash.

Tekshiruv ro'yxati: `VERIFICATION.md`. Play Store asoslari: `PLAY_STORE.md`.

Hujjatlar: `ARCHITECTURE.md`, `PRIVACY_POLICY.md`, `CHANGELOG.md`.

## Push xabarlar
Admin panelidan FCM xabarlari: sozlash, testlar, billing va deploy — [PUSH.md](PUSH.md).
