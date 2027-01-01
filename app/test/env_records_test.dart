import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/storage/env_records.dart';

void main() {
  final env = <String, dynamic>{
    'app': 'sanalar-va-vazifalar',
    'v': 3,
    'ls': <String, dynamic>{'notes-v1': '{"a":1}', 'x': null},
    'data': <String, dynamic>{
      'dates': [
        {'id': 1, 'extra': true}
      ],
      'tasks': <dynamic>[],
      'log': <String, dynamic>{'k': 2.5},
      'tb': <String, dynamic>{
        'tags': ['t'],
        'tables': [
          {
            'n': 'A',
            'cols': [
              {'id': 1}
            ],
            'rows': [
              for (var i = 0; i < 12; i++) {'v': <String, dynamic>{'1': '$i'}}
            ],
          },
          {'n': 'B', 'rows': <dynamic>[]},
          {'n': 'C'},
        ],
      },
    },
  };

  test('bo‘lib yig‘ilganda ma’lumot aynan saqlanadi', () {
    final back = joinEnv(splitEnv(env).reversed.toList());
    expect(sameJson(env, back), isTrue);
  });

  test('farqni sezadi', () {
    final recs = splitEnv(env)..removeWhere((r) => r.kind == 'row' && r.pos == 3);
    expect(sameJson(env, joinEnv(recs)), isFalse);
  });
}
