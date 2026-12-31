import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/cloud/record_merge.dart';

void main() {
  Object? merge(Object? base, Object? local, Object? remote) => jsonDecode(RecordMerge.merge(
      base == null ? null : jsonEncode(base), jsonEncode(local), jsonEncode(remote)));

  test('faqat bulutda o\'zgargan qiymat olinadi', () {
    expect(merge({'a': 1}, {'a': 1}, {'a': 2}), {'a': 2});
  });

  test('turli maydonlardagi o\'zgarishlar ikkalasi ham qoladi', () {
    expect(merge({'a': 1, 'b': 1}, {'a': 2, 'b': 1}, {'a': 1, 'b': 2}), {'a': 2, 'b': 2});
  });

  test('bir maydon ikki joyda o\'zgarsa telefondagi qoladi', () {
    expect(merge({'a': 1}, {'a': 2}, {'a': 3}), {'a': 2});
  });

  test('o\'chirilgan maydon qaytmaydi', () {
    expect(merge({'a': 1, 'b': 1}, {'a': 1}, {'a': 2, 'b': 1}), {'a': 2});
  });

  test('yulduz sarfi ikkala qurilmadan qo\'shiladi', () {
    expect(merge({'spent': 10}, {'spent': 15}, {'spent': 12}), {'spent': 17});
  });

  test('base bo\'lmasa sarfning kattasi olinadi', () {
    expect(merge(null, {'spent': 15}, {'spent': 12}), {'spent': 15});
  });

  test('ro\'yxat id bo\'yicha birlashadi, o\'chirilgani qaytmaydi', () {
    final a = {'id': 1}, b = {'id': 2}, c = {'id': 3}, d = {'id': 4};
    expect(merge([a, b], [a, b, c], [a, d]), [a, c, d]);
  });

  test('matn ichidagi JSON ham maydonma-maydon birlashadi', () {
    String s(int a, int b) => jsonEncode({'a': a, 'b': b});
    expect(merge({'k': s(1, 1)}, {'k': s(2, 1)}, {'k': s(1, 2)}), {'k': s(2, 2)});
  });
}
