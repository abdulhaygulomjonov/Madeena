import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/cloud/record_codec.dart';

void main() {
  test('canonical kalitlarni tartiblaydi', () {
    expect(
      RecordCodec.canonical({'b': {'d': 3, 'c': 2}, 'a': 1}),
      '{"a":1,"b":{"c":2,"d":3}}',
    );
  });

  test('keyFor yaroqli id ni saqlaydi, yaroqsizini xeshlaydi', () {
    expect(RecordCodec.keyFor('tasks', {'id': 'abc'}), 'tasks-abc');
    expect(RecordCodec.keyFor('ses', {'t': 123}), 'ses-123');
    expect(RecordCodec.keyFor('tasks', {'id': 'a b'}), matches(r'^tasks-[0-9a-f]{40}$'));
  });

  test('kolleksiya va o\'chirish qoidalari', () {
    expect(RecordCodec.collectionOf('row-1'), 'tables');
    expect(RecordCodec.collectionOf('daily-1'), 'blocks');
    expect(RecordCodec.collectionOf('xyz-1'), 'meta');
    expect(RecordCodec.deletable('tasks-1'), isTrue);
    expect(RecordCodec.deletable('pref-theme'), isFalse);
  });

  test('telefonga tegishli sozlamalar bulutga chiqmaydi', () {
    final out = RecordCodec.project({
      'x': {
        'prefs': {'theme': 'dark', 'g-email': 'a@b.uz', 'sync-last-at': '1'},
      },
    });
    expect(out, {'pref-theme': '"dark"'});
  });

  test('apply yozuv qo\'shadi va o\'chiradi', () {
    final pack = <String, dynamic>{
      'data': {
        'tasks': [
          {'id': 't1'},
        ],
      },
    };
    RecordCodec.apply(pack, {'tasks-t1': null, 'tasks-t2': jsonEncode({'id': 't2'})});
    expect(pack['data']['tasks'], [
      {'id': 't2'},
    ]);
  });

  test('jadval qatorlari ajratilib, tartibi bilan tiklanadi', () {
    final table = {
      'id': 'T',
      'n': 'Jadval',
      'rows': [
        {'id': 'r1'},
        {'id': 'r2'},
      ],
    };
    final records = RecordCodec.project({
      'data': {
        'tb': {
          'tables': [table],
        },
      },
    });
    expect(records.keys.where((k) => k.startsWith('row-')), hasLength(2));
    final pack = <String, dynamic>{};
    RecordCodec.apply(pack, records);
    expect(pack['data']['tb']['tables'], [table]);
  });
}
