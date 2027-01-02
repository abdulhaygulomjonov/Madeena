# Release Checklist & Versioning Policy

## Semantic Versioning (`app/pubspec.yaml`)
- Format: `MAJOR.MINOR.PATCH+BUILD_NUMBER`
- `BUILD_NUMBER` strictly increments for every Google Play upload.
- Tag releases with `git tag -a vX.Y.Z -m "Release X.Y.Z"` and verify release notes.

## Pre-Release Verification
1. Run `./app/verify-sync.sh` (manual sync verification script — `#94`).
2. Run `dart analyze` and `flutter test` with zero warnings/failures.
3. Run Android unit tests (`./gradlew testDebugUnitTest`).
4. Confirm release signing uses real keystore secrets (never debug key).
5. Confirm Firebase App Check is enabled for release builds.
6. Confirm ProGuard/R8 mapping file is archived for Play Console deobfuscation.
7. Confirm privacy policy (`docs/privacy.html`) and account deletion (`docs/delete-account.html`) links return HTTP 200.
