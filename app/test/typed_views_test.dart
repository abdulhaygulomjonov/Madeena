import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/models/focus.dart';
import 'package:madeena_app/core/models/time_block.dart';

void main() {
  test('FocusRun o\'zgarishlari asl Map\'ga yoziladi', () {
    final raw = <String, Object?>{'brk': 1, 'sw': 0, 'end': 10};
    final run = FocusRun(raw);
    expect(run.isBreak, isTrue);
    expect(run.isStopwatch, isFalse);
    expect(run.isPaused, isFalse);
    run.pausedSeconds = 30;
    run.endsAt = 99;
    expect(run.isPaused, isTrue);
    expect(raw['p'], 30);
    expect(raw['end'], 99);
  });

  test('FocusWallet boshqa maydonlarni saqlab qoladi', () {
    final raw = <String, Object?>{'grants': 'g', 'bonus': 5};
    final wallet = FocusWallet(raw);
    expect(wallet.owned, isEmpty);
    wallet.owned = ['h1'];
    wallet.spent = 3;
    expect(wallet.owned, ['h1']);
    expect(wallet.bonus, 5);
    expect(wallet.spent, 3);
    expect(raw['grants'], 'g');
  });

  test('TimeBlock buzilgan maydonlarda yiqilmaydi', () {
    final list = TimeBlock.listFrom([
      'axlat',
      {'id': 1, 'd': '2027-01-01', 's': '09:00', 'e': '10:00', 'n': ''},
      {'id': 2, 'd': '2027-01-01', 'n': '10'},
    ]);
    expect(list, hasLength(2));
    expect(list.first.hasTimes, isTrue);
    expect(list.first.reminderMinutes, isNull);
    expect(list.last.hasTimes, isFalse);
    expect(list.last.reminderMinutes, 10);
  });

  test('RepeatRule noto\'g\'ri qiymatlarni standartga keltiradi', () {
    final rule = RepeatRule.fromMap({
      't': 'week',
      'n': 0,
      'wd': [1, '3'],
      'lim': {'t': 'count', 'v': 0},
    });
    expect(rule.every, 1);
    expect(rule.weekdays, [1, 3]);
    expect(rule.limit!.count, 1);
    expect(rule.limit!.isNone, isFalse);
    expect(const RepeatLimit(type: 'none', value: '2').isNone, isTrue);
  });

  test('Activity: ro\'yxat bo\'lmasa bo\'sh, ikonka standart', () {
    expect(Activity.listFrom(null), isEmpty);
    expect(Activity.fromMap({'id': 1, 'n': 'Ish'}).icon, 'dot');
  });
}
