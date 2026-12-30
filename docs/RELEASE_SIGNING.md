# Release imzo (Play Store)

## 1. Keystore (bir marta)
```bash
keytool -genkey -v -keystore madeena-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias madeena
```
Faylni xavfsiz saqlang. Gitga **kiritmang**.

## 2. key.properties (android/)
```
storePassword=***
keyPassword=***
keyAlias=madeena
storeFile=/absolute/path/to/madeena-release.jks
```
`.gitignore` da `key.properties` va `*.jks` bo'lsin.

## 3. build.gradle.kts
Release signingConfig ni key.properties dan o'qing (standart Flutter shablon).

## 4. Tekshiruv
```bash
flutter build appbundle --release
apksigner verify --print-certs build/app/outputs/bundle/release/app-release.aab
```

## 5. GitHub Actions
Release workflow da secrets orqali keystore ulash. Debug keystore bilan Play'ga chiqarmang.

## 6. Play App Signing
Play Console'da App Signing yoqilgan bo'lsa, upload key alohida bo'lishi mumkin — hujjatlashtiring.
