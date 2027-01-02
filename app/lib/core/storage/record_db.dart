import '../models/keys.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'env_records.dart';

List<Rec> _prepare(Map<String, Object?> env) {
  final recs = splitEnv(env);
  if (!sameJson(env, joinEnv(recs))) throw StateError('Bo‘lish xatosi');
  return recs;
}

/// SQLite qatlami. Hozircha faqat sinov nusxasi: asosiy manba JSON fayl.
class RecordDb {
  final Database _db;
  RecordDb._(this._db);

  /// Android bitta qatorni ~2 MB dan katta o'qiy olmaydi.
  static const _maxChars = 500000;

  static Future<RecordDb> open() async {
    // Alohida nom: `madeena.db` eski versiyada boshqa tuzilma bilan yaratilgan bo'lishi mumkin.
    final path = p.join(await getDatabasesPath(), 'madeena_records.db');
    final db = await openDatabase(
      path,
      version: 1,
      onUpgrade: (db, oldVersion, newVersion) async {
        // Future schema migrations go here.
      },
      onOpen: (db) async {
      await db.execute('CREATE TABLE IF NOT EXISTS rec(kind TEXT NOT NULL, parent INTEGER NOT NULL, '
          'pos INTEGER NOT NULL, json TEXT NOT NULL, PRIMARY KEY(kind, parent, pos))');
    });
    return RecordDb._(db);
  }

  static Map<String, Object> _row(Rec r) =>
      {K.kind: r.kind, K.parent: r.parent, K.pos: r.pos, K.json: r.json};

  static Future<List<Rec>> _read(DatabaseExecutor x) async => [
        for (final m in await x.query('rec'))
          Rec(m[K.kind] as String, m[K.parent] as int, m[K.pos] as int, m[K.json] as String),
      ];

  /// Ko'chirish: bo'lish va tekshirish alohida oqimda; yozilgani qayta o'qib
  /// solishtiriladi, farq bo'lsa tranzaksiya bekor bo'ladi. Yozuvlar sonini qaytaradi.
  Future<int> migrate(Map<String, Object?> env) async {
    final recs = await compute(_prepare, env);
    if (recs.any((r) => r.json.length > _maxChars)) {
      throw StateError('Juda katta yozuv bor');
    }
    await _db.transaction((tx) async {
      await tx.delete('rec');
      final batch = tx.batch();
      for (final r in recs) {
        batch.insert('rec', _row(r));
      }
      await batch.commit(noResult: true);
      final saved = {for (final r in await _read(tx)) (r.kind, r.parent, r.pos): r.json};
      if (saved.length != recs.length || recs.any((r) => saved[(r.kind, r.parent, r.pos)] != r.json)) {
        throw StateError('Solishtirish mos kelmadi');
      }
    });
    return recs.length;
  }

  Future<Map<String, Object?>> load() async => joinEnv(await _read(_db));

  /// Bitta o'zgargan yozuvni saqlaydi.
  Future<void> put(Rec r) => _db.insert('rec', _row(r), conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> close() => _db.close();
}
