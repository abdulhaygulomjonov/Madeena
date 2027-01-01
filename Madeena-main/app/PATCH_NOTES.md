# Madeena sync hardening patch

This patch contains source changes for the sync improvements below. It is intended to be overlaid on the exact project revision supplied with `Madeena-main (2) (21).zip`.

## Included

- `UnifiedStore.onMutated` is connected to a 4-second debounced full sync. A mutation arriving during a sync schedules one follow-up cycle.
- Connectivity is checked against the Firestore HTTPS endpoint; returning online triggers a full sync (not only an outbox flush).
- Corrupt, unreadable, or structurally invalid sync-shadow JSON is quarantined when file-backed, reset, and treated as a recovered state so the client performs a full cloud reconciliation rather than trusting stale cursors. Corrupt outbox files are also quarantined before rebuilding the queue from local state.
- Concurrent record versions are archived (last 100) under the local preference `sync-conflicts` before merge. The stored entries include record key, timestamp, base, local, and remote JSON strings.
- Delete tombstones receive an `expireAt` timestamp 180 days ahead. Firestore rules allow and validate this field.
- Regression tests cover corrupt-shadow recovery, conflict archival, global zikr totals, per-zikr multi-device aggregation, and generation-based reset behaviour.
- Global zikr reset now uses a generation marker. Old device contributions are ignored after reset; offline increments accumulated since the last successful sync are carried into the new generation.
- Per-zikr contributions carry the same generation, so reset does not resurrect historical per-zikr totals. A legacy reset from older app versions is detected as a backwards local total during upgrade.
- Connectivity restoration is detected by a lightweight TCP probe to Firestore every 20 seconds; no new Flutter package or lockfile update is required.

## Required Firebase Console / CLI action

Firestore TTL is not enabled by deploying security rules. Enable TTL for the `expireAt` field on each user-data collection group:

```sh
for collection in tasks tables dates timeline blocks memos prefs meta; do
  gcloud firestore fields ttls update expireAt \
    --collection-group="$collection" --enable-ttl --database='(default)'
done
```

TTL activation can take time. Do not expect old tombstones to disappear immediately.

## Verification still required

The current build environment does not contain Flutter/Dart and has no network access, so `dart format`, `flutter analyze`, `flutter test`, and Android build could not be executed here. Source-level checks and ZIP integrity checks are performed, but compilation and runtime success are not claimed. Run `./verify-sync.sh` from `Madeena-main/app` after applying the patch. It formats the changed Dart files, enforces the lockfile, runs analyzer and tests, then builds a debug ARM64 APK.

Then run the two-device scenarios from the acceptance checklist: concurrent per-zikr counts, simultaneous note edits, delete-vs-edit, and force-stop during upload. This patch does **not** claim those device-level checks have passed.

## Scope limitation

This patch does not add WorkManager background execution. The existing sync depends on the app's authenticated REST session and local provider graph; adding a background worker without a separately designed secure token/session bootstrap would risk failed or unsafe background writes. Sync is triggered while the app is running, on resume/pause, on local mutations, and on connectivity restoration.

Global and per-zikr counters use independent per-device contribution documents and a shared reset generation. This avoids summing already-aggregated totals and prevents pre-reset contributions from reappearing after a device reconnects.

## Background execution decision

WorkManager is deliberately not added in this archive. The app's sync auth provider obtains a short-lived Google/Firebase token through the foreground Android native bridge (`gAuth`) and the service depends on the live Riverpod graph. A headless worker cannot safely call that bridge or recreate the graph. Persisting a bearer token for periodic background use would create a credential-storage/security problem; adding only the WorkManager dependency would be a nonfunctional feature. A correct background implementation needs a native secure refresh-token/session design and explicit lifecycle tests. Foreground sync is wired to local mutations, app startup/resume, periodic five-minute cycles, and connectivity restoration.
