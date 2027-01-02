import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/features/focus/focus_timer_math.dart';

void main() {
  group('FocusTimerMath', () {
    test('remainingSeconds clamps edges cleanly', () {
      expect(FocusTimerMath.remainingSeconds(totalSeconds: 0, elapsedSeconds: 5), 0);
      expect(FocusTimerMath.remainingSeconds(totalSeconds: 60, elapsedSeconds: -5), 60);
      expect(FocusTimerMath.remainingSeconds(totalSeconds: 60, elapsedSeconds: 25), 35);
      expect(FocusTimerMath.remainingSeconds(totalSeconds: 60, elapsedSeconds: 99), 0);
    });

    test('progressFraction stays within 0..1', () {
      expect(FocusTimerMath.progressFraction(totalSeconds: 0, elapsedSeconds: 10), 0.0);
      expect(FocusTimerMath.progressFraction(totalSeconds: 100, elapsedSeconds: -1), 0.0);
      expect(FocusTimerMath.progressFraction(totalSeconds: 100, elapsedSeconds: 50), 0.5);
      expect(FocusTimerMath.progressFraction(totalSeconds: 100, elapsedSeconds: 120), 1.0);
    });

    test('stopwatchStage and min threshold', () {
      expect(FocusTimerMath.stopwatchStage(0), 0);
      expect(FocusTimerMath.stopwatchStage(299), 0);
      expect(FocusTimerMath.stopwatchStage(300), 1);
      expect(FocusTimerMath.stopwatchStage(60 * 60), 9);
      expect(FocusTimerMath.isValidStopwatchSession(59), isFalse);
      expect(FocusTimerMath.isValidStopwatchSession(60), isTrue);
    });
  });
}
