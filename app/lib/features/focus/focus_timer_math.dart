/// Pure timer calculation helpers for Focus / Stopwatch sessions.
/// Extracted from `focus_store.dart` for deterministic unit testing.
class FocusTimerMath {
  const FocusTimerMath._();

  static const int stopwatchFullMinutes = 45;
  static const int stopwatchStageMinutes = 5;
  static const int stopwatchMinSeconds = 60;

  /// Clamps remaining seconds between `0` and `totalSeconds`.
  static int remainingSeconds({
    required int totalSeconds,
    required int elapsedSeconds,
  }) {
    if (totalSeconds <= 0) return 0;
    final rem = totalSeconds - elapsedSeconds;
    if (rem <= 0) return 0;
    if (rem > totalSeconds) return totalSeconds;
    return rem;
  }

  /// Returns progress in `[0.0, 1.0]`.
  static double progressFraction({
    required int totalSeconds,
    required int elapsedSeconds,
  }) {
    if (totalSeconds <= 0) return 0.0;
    final raw = elapsedSeconds / totalSeconds;
    if (raw <= 0.0) return 0.0;
    if (raw >= 1.0) return 1.0;
    return raw;
  }

  /// Returns growth stage in `[0, 9]` for stopwatch mode.
  static int stopwatchStage(int elapsedSeconds) {
    if (elapsedSeconds <= 0) return 0;
    final minutes = elapsedSeconds ~/ 60;
    final stage = minutes ~/ stopwatchStageMinutes;
    return stage > 9 ? 9 : stage;
  }

  /// Returns true when a stopwatch session is long enough to count.
  static bool isValidStopwatchSession(int elapsedSeconds) =>
      elapsedSeconds >= stopwatchMinSeconds;
}
