import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/models/keys.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';
import 'package:madeena_app/core/storage/table_trash.dart';
import 'package:madeena_app/core/storage/unified_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(PrefsStore, UnifiedStore)> makeStores() async {
    mockPathProvider(); // saqlash diskka yozadi: testda vaqtinchalik papka
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    final prefs = PrefsStore(sp);
    final store = UnifiedStore(prefs, backupLoader: () async => null);
    await store.ensureLoaded();
    return (prefs, store);
  }

  test('trashTable jadvalni saqlaydi va 30 kundan eskisini filtrlaydi', () async {
    final (prefs, _) = await makeStores();
    final oldAt = DateTime.now().subtract(const Duration(days: 31)).millisecondsSinceEpoch;
    await prefs.setString(
      'pg-trash-tb',
      jsonEncode([
        {K.at: oldAt, K.items: {K.id: 'old', K.n: 'Eski'}},
      ]),
    );
    await trashTable(prefs, {K.id: 't1', K.n: 'Yangi jadval'});

    final list = tableTrash(prefs);
    expect(list, hasLength(1));
    expect((list.single[K.items] as Map)[K.n], 'Yangi jadval');
  });

  test('restoreTable jadvalni yangi ID bilan qaytaradi va savatdan o‘chiradi', () async {
    final (prefs, store) = await makeStores();
    await trashTable(prefs, {K.id: 'old-id', K.n: 'Tiklanadigan'});
    final entry = tableTrash(prefs).single;
    final at = entry[K.at] as int;

    await restoreTable(prefs, store, at, 'new-id');

    final tables = (store.data[K.tb] as Map)[K.tables] as List;
    expect(tables, hasLength(1));
    expect((tables.single as Map)[K.id], 'new-id');
    expect((tables.single as Map)[K.n], 'Tiklanadigan');
    expect(tableTrash(prefs), isEmpty);
  });

  test('restoreTable mavjud bo‘lmagan vaqt belgisi uchun hech narsa qilmaydi', () async {
    final (prefs, store) = await makeStores();
    await restoreTable(prefs, store, 123456, 'x');
    final tables = (store.data[K.tb] as Map)[K.tables] as List;
    expect(tables, isEmpty);
  });
}
