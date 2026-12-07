# Madeena / Muslim lifestyle (Flutter + Kotlin)

1:1 native Flutter + Kotlin rewrite of the Madeena / Muslim lifestyle Android app.

- **Application ID:** `uz.madeena.app`
- **Native Kotlin Package:** `uz.sanalar.app`
- **Signing Keystore:** `android/app/debug.keystore` (`androiddebugkey` / `android`) — preserves in-place updates and Google OAuth SHA-1.

## Build Steps
1. Place bundled TTF fonts into `assets/fonts/`:
   - `BricolageGrotesque-Regular.ttf`, `BricolageGrotesque-SemiBold.ttf`, `BricolageGrotesque-Bold.ttf`
   - `AmiriQuran-Regular.ttf`
2. Run:
   ```bash
   flutter pub get
   flutter analyze
   flutter test
   flutter build apk --release
   ```

## User Data Migration ("Ma’lumotlarni tiklash")
1. **Google Drive (`appDataFolder`):** Sign in with the same Google account in **Sozlamalar → Google bilan kirish** and restore your cloud snapshot.
2. **JSON Export:** Paste or import a previously exported `madeena-backup.json` in **Eksport → Ma’lumotlarni tiklash**.
3. **In-place APK update:** Installing over the previous Capacitor app preserves the `uz.madeena.app` UID and internal storage.
