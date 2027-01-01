import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'env_records.dart';

/// SQLite qatlami. Hozircha ilovaga ulanmagan (1-bosqich).
class RecordDb {
  final Database _db;
  RecordDb._(this._db);

  /// Android bitta qatorni ~2 MB dan katta o'qiy olmaydi.
  static const _maxChars = 500000;

  static Future<RecordDb> open() async {
    final path = p.join(await getDatabasesPath(), 'madeena.db');
    final db = await openDatabase(path, version: 1, onCreate: (db, _) async {
      await db.execute('CREATE TABLE rec(kind TEXT NOT NULL, parent INTEGER NOT NULL, '
          'pos INTEGER NOT NULL, json TEXT NOT NULL, PRIMARY KEY(kind, parent, pos))');
    });
    return RecordDb._(db);
  }

  static Map<String, Object> _row(Rec r) =>
      {'kind': r.kind, 'parent': r.parent, 'pos': r.pos, 'json': r.json};

  static Future<List<Rec>> _read(DatabaseExecutor x) async => [
        for (final m in await x.query('rec'))
          Rec(m['kind'] as String, m['parent'] as int, m['pos'] as int, m['json'] as String),
      ];

  /// Ko'chirish: yozadi, qayta o'qib solishtiradi; farq bo'lsa tranzaksiya bekor bo'ladi.
  Future<void> migrate(Map<String, dynamic> env) => _db.transaction((tx) async {
        final recs = splitEnv(env);
        if (recs.any((r) => r.json.length > _maxChars)) {
          throw StateError('Juda katta yozuv bor: ko‘chirilmadi');
        }
        await tx.delete('rec');
        final batch = tx.batch();
        for (final r in recs) {
          batch.insert('rec', _row(r));
        }
        await batch.commit(noResult: true);
        if (!sameJson(env, joinEnv(await _read(tx)))) {
          throw StateError('Solishtirish mos kelmadi');
        }
      });

  Future<Map<String, dynamic>> load() async => joinEnv(await _read(_db));

  /// Bitta o'zgargan yozuvni saqlaydi.
  Future<void> put(Rec r) => _db.insert('rec', _row(r), conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> close() => _db.close();
}
