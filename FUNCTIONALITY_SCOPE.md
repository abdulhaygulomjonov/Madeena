# Functionality reliability patch — bounded scope

## Scope
This patch addresses one narrowly defined correctness requirement in `UnifiedStore`:

**Concurrent initialization must perform exactly one backup read and every concurrent caller must receive the same initialized envelope.** A failed read must not leave a stale in-flight future that prevents a later explicit reload from retrying.

## Changes
- Replaced the 50 ms polling/boolean loading guard with a shared in-flight `Future`.
- Added an injectable backup loader so concurrency and retry behavior can be tested deterministically.
- Made `reloadFromDisk()` wait for an in-flight initialization before starting a fresh read.
- Added regression tests for single-flight initialization and retry after a failed read.

## Verification status
- Source-level review: completed.
- ZIP integrity: checked when packaged.
- Flutter analyzer and test runner: **not run**; this environment does not contain Flutter or Dart SDK.
- Device / Android integration test: not run.

This patch does not establish that the whole application's functionality is 10/10. It targets only the stated storage-initialization concurrency contract. The score should be marked verified only after `flutter analyze` and `flutter test` pass in a Flutter-enabled environment.
