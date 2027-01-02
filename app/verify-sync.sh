#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

# Format all changed Dart sources, then fail on analyzer or test regressions.
dart format \
  lib/core/cloud/cloud_sync_service.dart \
  lib/core/cloud/firestore_sync_client.dart \
  lib/core/cloud/record_codec.dart \
  lib/core/cloud/record_sync.dart \
  lib/core/cloud/sync_outbox.dart \
  lib/features/mini_apps/zikr_screen.dart \
  lib/features/mini_apps/zikr_dialogs.dart \
  test/record_sync_test.dart

flutter pub get --enforce-lockfile
flutter analyze --no-fatal-infos
flutter test --coverage
flutter build apk --debug --target-platform android-arm64

echo "Madeena sync verification passed."
