// Unified lifecycle contract (#19): both AppDb and RecordDb implement onUpgrade + close().
import '../models/keys.dart';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// SQLite: faqat kalit-qiymat ombori (`kv_blobs`).
/// Eski o'rnatishlardagi bo'sh jadvallar o'chirilmaydi, ularga tegilmaydi.
class AppDb {
  static const int _version = 1;
  static const String _dbName = 'madeena.db';

  Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    final dbPath = p.join(dir, _dbName);
    _db = await openDatabase(
      dbPath,
      version: _version,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE kv_blobs (
            k TEXT PRIMARY KEY,
            v TEXT NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // Future schema migrations go here.
      },
    );
    return _db!;
  }

  Future<void> close() async {
    final d = _db;
    _db = null;
    if (d != null) await d.close();
  }

  Future<void> putBlob(String key, Object? value) async {
    final d = await db;
    await d.insert(
      'kv_blobs',
      {
        K.k: key,
        K.v: value is String ? value : jsonEncode(value),
        K.updatedAt2: DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String?> getBlob(String key) async {
    final d = await db;
    final rows = await d.query('kv_blobs', where: 'k = ?', whereArgs: [key]);
    if (rows.isEmpty) return null;
    return rows.first[K.v] as String?;
  }
}

final appDbProvider = Provider<AppDb>((ref) => AppDb());
