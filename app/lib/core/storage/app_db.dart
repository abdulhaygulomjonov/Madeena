import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Incremental local SQLite database for Madeena.
/// Saves per changed record rather than re-serializing the entire JSON blob.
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
        await db.execute('''
          CREATE TABLE tasks (
            id INTEGER PRIMARY KEY,
            title TEXT NOT NULL,
            done INTEGER NOT NULL DEFAULT 0,
            due_date TEXT,
            due_time TEXT,
            repeat_json TEXT,
            reminder_json TEXT,
            category TEXT,
            sort_order INTEGER NOT NULL DEFAULT 0,
            updated_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE tables_meta (
            id INTEGER PRIMARY KEY,
            name TEXT NOT NULL,
            cols_json TEXT NOT NULL,
            cfg_json TEXT,
            tags_json TEXT,
            sort_order INTEGER NOT NULL DEFAULT 0,
            updated_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE table_rows (
            table_id INTEGER NOT NULL,
            row_id INTEGER NOT NULL,
            row_index INTEGER NOT NULL,
            cells_json TEXT NOT NULL,
            styles_json TEXT,
            updated_at INTEGER NOT NULL,
            PRIMARY KEY (table_id, row_id)
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_table_rows_order ON table_rows(table_id, row_index)',
        );
        await db.execute('''
          CREATE TABLE notes (
            id INTEGER PRIMARY KEY,
            title TEXT NOT NULL,
            body TEXT NOT NULL,
            tags_json TEXT,
            pinned INTEGER NOT NULL DEFAULT 0,
            updated_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE dates_items (
            id INTEGER PRIMARY KEY,
            title TEXT NOT NULL,
            date_iso TEXT NOT NULL,
            remind_days INTEGER,
            remind_time TEXT,
            updated_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE journal_entries (
            module TEXT NOT NULL,
            id INTEGER NOT NULL,
            group_id INTEGER NOT NULL,
            title TEXT NOT NULL,
            body TEXT NOT NULL,
            amal INTEGER NOT NULL DEFAULT 0,
            timeline_sec INTEGER NOT NULL DEFAULT 0,
            sort_order INTEGER NOT NULL DEFAULT 0,
            updated_at INTEGER NOT NULL,
            PRIMARY KEY (module, id)
          )
        ''');
        await db.execute('''
          CREATE TABLE timeline_blocks (
            id INTEGER PRIMARY KEY,
            section TEXT NOT NULL,
            title TEXT NOT NULL,
            start_min INTEGER,
            end_min INTEGER,
            repeat_json TEXT,
            color TEXT,
            sticker TEXT,
            updated_at INTEGER NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  Future<void> putBlob(String key, dynamic value) async {
    final d = await db;
    await d.insert(
      'kv_blobs',
      {
        'k': key,
        'v': value is String ? value : jsonEncode(value),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String?> getBlob(String key) async {
    final d = await db;
    final rows = await d.query('kv_blobs', where: 'k = ?', whereArgs: [key]);
    if (rows.isEmpty) return null;
    return rows.first['v'] as String?;
  }

  Future<void> upsertTableRow({
    required int tableId,
    required int rowId,
    required int rowIndex,
    required Map<String, dynamic> cells,
    Map<String, dynamic>? styles,
  }) async {
    final d = await db;
    await d.insert(
      'table_rows',
      {
        'table_id': tableId,
        'row_id': rowId,
        'row_index': rowIndex,
        'cells_json': jsonEncode(cells),
        'styles_json': styles == null ? null : jsonEncode(styles),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> loadTableRows(
    int tableId, {
    int limit = 200,
    int offset = 0,
  }) async {
    final d = await db;
    return d.query(
      'table_rows',
      where: 'table_id = ?',
      whereArgs: [tableId],
      orderBy: 'row_index ASC',
      limit: limit,
      offset: offset,
    );
  }

  Future<void> upsertTask(Map<String, dynamic> task) async {
    final d = await db;
    await d.insert(
      'tasks',
      {
        ...task,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteTask(int id) async {
    final d = await db;
    await d.delete('tasks', where: 'id = ?', whereArgs: [id]);
  }
}

final appDbProvider = Provider<AppDb>((ref) => AppDb());
