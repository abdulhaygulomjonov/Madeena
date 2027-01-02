import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/storage/original_import.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';
import 'package:madeena_app/core/storage/unified_store.dart';
import 'package:madeena_app/features/assistive/assist_store.dart';

void main() {
  test('UserPrefs JSON aylanishi va standart qiymatlar', () {
    const p = UserPrefs(theme: 'dark', sound: false, dk: '20:00');
    final back = UserPrefs.fromJson(p.toJson());
    expect(back.toJson(), p.toJson());
    expect(UserPrefs.fromJson({}).toJson(), const UserPrefs().toJson());
  });

  test('gNorm yetishmagan maydonlarni to‘ldiradi, borini saqlaydi', () {
    final d = UnifiedStore.gNorm({
      'tasks': [1],
      'f40': 'eski'
    });
    expect(d['tasks'], [1]);
    expect((d['tb'] as Map)['tables'], isEmpty);
    expect(d['cats'], isNotEmpty);
    expect(d.containsKey('f40'), isFalse);
  });

  test('BackupStats qator, ustun va belgilarni sanaydi', () {
    final s = BackupStats({
      'data': {
        'tb': {
          'tables': [
            {
              'n': 'T',
              'cols': [
                {'id': 1, 't': 'check'}
              ],
              'rows': [
                {
                  'v': {'1': true}
                },
                {'v': <String, dynamic>{}},
              ],
            }
          ]
        }
      }
    });
    expect([s.tables, s.rows, s.cols, s.filled, s.checked], [1, 2, 1, 1, 1]);
  });

  test('AssistApp.parseList yaroqsiz elementlarni tashlaydi', () {
    final list = AssistApp.parseList([
      {'p': 'a.b', 'n': 'A'},
      {'n': 'paketsiz'},
      5,
      {'p': 'c.d'},
    ]);
    expect(list.map((e) => e.name), ['A', 'c.d']);
    expect(AssistApp.parseList(null), isEmpty);
  });
}
