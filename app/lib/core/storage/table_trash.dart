import 'dart:convert';

import '../models/keys.dart';
import 'prefs_store.dart';
import 'unified_store.dart';

/// O'chirilgan jadvallar savati: 30 kun, faqat shu telefonda.
const _key = 'pg-trash-tb';

List<Map<String, Object?>> tableTrash(PrefsStore prefs) {
  final limit = DateTime.now().subtract(const Duration(days: 30)).millisecondsSinceEpoch;
  return [
    for (final e in jsonDecode(prefs.getString(_key) ?? '[]') as List)
      if (((e as Map)[K.at] as int) >= limit) Map<String, Object?>.from(e),
  ];
}

Future<void> trashTable(PrefsStore prefs, Object? table) => prefs.setString(
    _key,
    jsonEncode([
      ...tableTrash(prefs),
      {K.at: DateTime.now().millisecondsSinceEpoch, K.items: table},
    ]));

/// Yangi id beriladi: eski id bulutda o'chirilgan deb belgilangan bo'lishi mumkin.
Future<void> restoreTable(PrefsStore prefs, UnifiedStore store, int at, Object newId) async {
  final all = tableTrash(prefs);
  final i = all.indexWhere((e) => e[K.at] == at);
  if (i < 0) return;
  final table = Map<String, Object?>.from(all[i][K.items] as Map);
  table[K.id] = newId;
  await store.mutateData((data) => ((data[K.tb] as Map)[K.tables] as List).add(table));
  all.removeAt(i);
  await prefs.setString(_key, jsonEncode(all));
}
