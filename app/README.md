# Madeena (Flutter + Kotlin)

- **Application ID:** `uz.madeena.app` (sinov suffiksi olib tashlangan)
- **Native Kotlin paket:** `uz.sanalar.app`
- **Shriftlar:** CI `fonttools` bilan BricolageGrotesque dan 400/600/700 vaznlarni avtomatik yasaydi.
  Mahalliy build uchun `assets/fonts/` ga shu 3 ta fayl va `AmiriQuran-Regular.ttf` qo'ying.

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
