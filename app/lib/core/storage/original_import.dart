import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Asl ilova zaxirasini (`madeena-zaxira-*.json`, `tracker-sync.json`)
/// BAYTMA-BAYT saqlaydi. Qayta kodlash yo'q, eski nusxalar o'chirilmaydi.
/// SQLite ishlatilmaydi: Android'da bitta qator ~2 MB dan oshsa o'qilmaydi.

/// JS dagi `if (v)` bilan bir xil.
bool jsTruthy(dynamic v) => !(v == null || v == false || v == 0 || v == '');

Map<String, dynamic> parseBackup(Uint8List bytes) {
  final env = jsonDecode(utf8.decode(bytes));
  if (env is! Map<String, dynamic>) throw const FormatException('Fayl formati noto\'g\'ri');
  final data = env['data'];
  if (data is! Map || data['tb'] is! Map || data['tb']['tables'] is! List) {
    throw const FormatException('Faylda data.tb.tables yo\'q: asl ilova zaxirasi emas');
  }
  return env;
}

class BackupStats {
  int tables = 0, rows = 0, cols = 0, filled = 0, checked = 0, colored = 0;
  final lines = <String>[];

  BackupStats(Map<String, dynamic> env) {
    for (final t in env['data']['tb']['tables'] as List) {
      final tc = t['cols'] as List, tr = t['rows'] as List;
      var f = 0, k = 0, c = 0;
      for (final r in tr) {
        final v = (r['v'] as Map?) ?? const {};
        f += v.values.where(jsTruthy).length;
        for (final col in tc) {
          if (col['t'] == 'check' && jsTruthy(v['${col['id']}'])) k++;
        }
        c += (r['bg'] as Map?)?.length ?? 0;
      }
      tables++;
      rows += tr.length;
      cols += tc.length;
      filled += f;
      checked += k;
      colored += c;
      lines.add('${t['n']}: ${tr.length} qator, ${tc.length} ustun, $f to\'la, $k belgi, $c rangli');
    }
  }

  String text() => 'JAMI: $tables jadval, $rows qator, $cols ustun, $filled to\'la, '
      '$checked belgi, $colored rangli\n\n${lines.join('\n')}';
}

Future<Directory> _dir() async {
  final d = Directory('${(await getApplicationDocumentsDirectory()).path}/orig');
  await d.create(recursive: true);
  return d;
}

/// Tahrirlangan ishchi nusxa. Import qilingan asl fayllarga tegilmaydi.
Future<File> _work() async {
  final d = Directory('${(await _dir()).path}/work');
  await d.create(recursive: true);
  return File('${d.path}/current.json');
}

/// Ishchi nusxa bo'lsa o'sha, bo'lmasa oxirgi import (import bo'lmagan bo'lsa null).
Future<Map<String, dynamic>?> loadBackup() async {
  await _queue;
  final work = await _work();
  if (await work.exists()) return parseBackup(await work.readAsBytes());
  final files = (await _dir())
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  if (files.isEmpty) return null;
  return parseBackup(await files.last.readAsBytes());
}

Future<void> _queue = Future.value();

/// Tahrirdan keyin saqlash: navbat bilan, avval .tmp ga, so'ng almashtiriladi.
Future<void> saveWork(Map<String, dynamic> env) {
  final text = jsonEncode(env);
  final job = _queue.then((_) async {
    final work = await _work();
    final tmp = File('${work.path}.tmp');
    await tmp.writeAsString(text, flush: true);
    await tmp.rename(work.path);
  });
  _queue = job.catchError((Object _) {});
  return job;
}

/// Yozadi, qayta o'qib baytlarni solishtiradi, faqat mos bo'lsa qabul qiladi.
Future<BackupStats> importBackup(Uint8List bytes) async {
  final stats = BackupStats(parseBackup(bytes));
  final base = '${(await _dir()).path}/${DateTime.now().millisecondsSinceEpoch}';
  final tmp = File('$base.tmp');
  await tmp.writeAsBytes(bytes, flush: true);
  if (!listEquals(await tmp.readAsBytes(), bytes)) {
    await tmp.delete();
    throw const FileSystemException('Yozilgan fayl aslidan farq qildi, import bekor qilindi');
  }
  await tmp.rename('$base.json');
  // Yangi import ko'rinsin: tahrirlangan nusxa o'chirilmaydi, chetga olinadi.
  await _queue;
  final work = await _work();
  if (await work.exists()) await work.rename('$base.edited-old');
  return stats;
}
