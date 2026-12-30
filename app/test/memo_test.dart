import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/features/notifications/memo_store.dart';

void main() {
  test('memoRange fills interval inclusively', () {
    expect(memoRange(8 * 60, 10 * 60, 60), ['08:00', '09:00', '10:00']);
    expect(memoRange(10 * 60, 8 * 60, 60), isEmpty);
    expect(memoRange(0, 60, 0), isEmpty);
  });

  test('Memo json round trip normalises and sorts times', () {
    final m = Memo.fromJson({'id': 5, 'text': 'x', 'times': ['9:05', '08:00', 'bad', '08:00'], 'on': 1})!;
    expect(m.times, ['08:00', '09:05']);
    expect(m.on, isTrue);
    expect(Memo.fromJson(m.toJson())!.times, m.times);
  });
}
