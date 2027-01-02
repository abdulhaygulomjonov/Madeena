# Madeena synchronization hardening patch

Target: uploaded `Madeena-main (2) (22).zip` snapshot. Archive paths are relative to the repository root (`app/...`).

## Included changes
- Debounced full sync after local mutations, with one queued follow-up cycle if a sync is already running.
- Periodic Firestore connectivity probe and full sync when connectivity returns.
- Quarantine/recovery for corrupt sync-shadow and outbox state files.
- Local conflict snapshots (last 100) for conflicting records.
- Per-device global and per-zikr counters with reset generations.
- 180-day `expireAt` on delete tombstones and matching Firestore rule validation.
- `app/firestore-ttl.sh` to request TTL policies for the relevant Firestore collection groups.

## Apply
Overlay the `app/` directory from this archive onto the repository's `app/` directory. Review the resulting diff before committing.

## Required external action
Firestore TTL is not enabled by deploying security rules. A Firebase/GCP administrator must authenticate with `gcloud`, set `GOOGLE_CLOUD_PROJECT`, and run `bash app/firestore-ttl.sh`. Confirm the TTL policy status in Google Cloud Console. TTL cleanup is asynchronous.

## Verification status
The supplied GitHub screenshot reports 510 Flutter tests passed and a successful APK build, but those results predate this patch and do not validate these changes. This execution environment has no Flutter/Dart SDK, so this patch has **not** been compiled or run here. Run `bash app/verify-sync.sh` in a Flutter environment/CI, then perform the two-device acceptance tests. Do not treat this archive as a certified 120/120 release until those checks pass.

## Scope limitation
WorkManager background execution is not included. The current auth path relies on a foreground Android native bridge and the live Riverpod graph; adding a headless worker without a secure background auth/session bootstrap would be unsafe and nonfunctional. This patch handles foreground mutation, startup/resume, periodic, and connectivity-restoration triggers.
