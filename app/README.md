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
Cloud Firestore sinxroni orqali: Sozlamalar → Google bilan kirish. Akkauntsiz: eksport/import fayli.
Google Drive ishlatilmaydi.

Tekshiruv ro'yxati: `VERIFICATION.md`. Play Store asoslari: `PLAY_STORE.md`.

Hujjatlar: `ARCHITECTURE.md`, `SECURITY.md`, `PRIVACY_POLICY.md`, `CHANGELOG.md`.

## Testlar
- `flutter test --coverage`: unit va widget testlar (`test/`). Native kanal, saqlash va tarmoq soxtalashtiriladi (`test/helpers/test_env.dart`).
- Firestore qoidalari (Node 22, Java 21):
  ```bash
  cd test/firestore_rules && npm install && cd ../..
  npx firebase-tools@14 emulators:exec --only firestore --project madeena-rules-test "cd test/firestore_rules && npm test"
  ```
- Kotlin unit testlari (`android/app/src/test`): `flutter build apk --debug`, keyin `cd android && ./gradlew :app:testDebugUnitTest`. UI qismi `VERIFICATION.md` bo‘yicha qurilmada tekshiriladi.
