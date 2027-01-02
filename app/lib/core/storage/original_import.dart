import '../models/keys.dart';
import '../utils/perf.dart';
import '../app_log.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Asl ilova zaxirasini (`madeena-zaxira-*.json`, `tracker-sync.json`)
/// BAYTMA-BAYT saqlaydi (import qilingan fayllar qayta kodlanmaydi; faqat oxirgi 2 nusxa qoladi).
/// SQLite ishlatilmaydi: Android'da bitta qator ~2 MB dan oshsa o'qilmaydi.

/// JS dagi `if (v)` bilan bir xil.
bool jsTruthy(Object? v) => !(v == null || v == false || v == 0 || v == '');

Map<String, Object?> parseBackup(Uint8List bytes) {
  final env = jsonDecode(utf8.decode(bytes));
  if (env is! Map<String, Object?>) throw const FormatException('Fayl formati noto\'g\'ri');
  final data = env[K.data];
  if (data is! Map || data[K.tb] is! Map || data[K.tb][K.tables] is! List) {
    throw const FormatException('Faylda data.tb.tables yo\'q: asl ilova zaxirasi emas');
  }
  return env;
}

class BackupStats {
  int tables = 0, rows = 0, cols = 0, filled = 0, checked = 0, colored = 0;
  final lines = <String>[];

  BackupStats(Map<String, Object?> env) {
    for (final t in ((env[K.data] as Map)[K.tb] as Map)[K.tables] as List) {
      final tc = t[K.cols] as List, tr = t[K.rows] as List;
      var f = 0, k = 0, c = 0;
      for (final r in tr) {
        final v = (r[K.v] as Map?) ?? const {};
        f += v.values.where(jsTruthy).length;
        for (final col in tc) {
          if (col[K.t] == 'check' && jsTruthy(v['${col[K.id]}'])) k++;
        }
        c += (r[K.bg] as Map?)?.length ?? 0;
      }
      tables++;
      rows += tr.length;
      cols += tc.length;
      filled += f;
      checked += k;
      colored += c;
      lines.add('${t[K.n]}: ${tr.length} qator, ${tc.length} ustun, $f to\'la, $k belgi, $c rangli');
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

Future<Directory> _snapDir() async {
  final d = Directory('${(await _dir()).path}/work/snaps');
  await d.create(recursive: true);
  return d;
}

/// Faylni o'qib, to'g'ri ma'lumot ekanini tekshiradi (null = yaroqsiz yoki yo'q).
Future<Map<String, Object?>?> _tryRead(File f) async {
  try {
    if (!await f.exists()) return null;
    return parseBackup(await f.readAsBytes());
  } catch (caughtError, caughtStack) {
    AppLog.error(caughtError, caughtStack, 'original_import');
    return null;
  }
}

/// Saqlanadigan rescue nusxalar soni (har bir asosiy fayl uchun).
const _maxRescue = 10;

/// Nusxa vaqti fayl nomidan olinadi: `.rescue-<ms>`, `snap_YYYYMMDD` (eski rescue ham kun bilan).
int _stampMs(File f) {
  final m = RegExp(r'(?:\.rescue-|snap_)(\d+)').firstMatch(f.uri.pathSegments.last);
  if (m == null) return 0;
  final d = m.group(1)!;
  if (d.length != 8) return int.parse(d);
  return DateTime(int.parse(d.substring(0, 4)), int.parse(d.substring(4, 6)), int.parse(d.substring(6)))
      .millisecondsSinceEpoch;
}

/// `f` ning rescue nusxalari, eng yangisi birinchi.
List<File> _rescuesOf(File f) {
  final prefix = '${f.uri.pathSegments.last}.rescue-';
  return f.parent
      .listSync()
      .whereType<File>()
      .where((x) => x.uri.pathSegments.last.startsWith(prefix))
      .toList()
    ..sort((a, b) => _stampMs(b).compareTo(_stampMs(a)));
}

/// Ustidan yozilishidan oldin fayl nusxasini saqlab qoladi. Har bir yangi holat alohida
/// nusxa bo'ladi; oxirgi nusxa bilan bir xil bo'lsa takrorlanmaydi.
Future<void> preserveCopy(File f) async {
  try {
    if (!await f.exists()) return;
    final old = _rescuesOf(f);
    if (old.isNotEmpty && listEquals(await old.first.readAsBytes(), await f.readAsBytes())) return;
    var stamp = DateTime.now().millisecondsSinceEpoch;
    if (old.isNotEmpty && stamp <= _stampMs(old.first)) stamp = _stampMs(old.first) + 1;
    await f.copy('${f.path}.rescue-$stamp');
    for (final extra in _rescuesOf(f).skip(_maxRescue)) {
      await extra.delete();
    }
  } catch (err, stack) { AppLog.error(err, stack, 'original_import'); }
}

/// Yuklash umuman yiqilganda ishchi fayl va zaxirasini asrab qoladi.
Future<void> preserveWork() async {
  try {
    final work = await _work();
    await preserveCopy(work);
    await preserveCopy(File('${work.path}.bak'));
  } catch (err, stack) { AppLog.error(err, stack, 'original_import'); }
}

/// [loadBackup] zaxira nusxadan tiklaganini bildiruvchi belgi.
const kRecoveredMark = '_recovered';

/// O'zini tiklaydigan yuklash: current.json → current.json.bak → eng yangi rescue yoki kunlik
/// nusxa → oxirgi import. Buzilgan fayl topilsa, keyingisiga o'tadi.
Future<Map<String, Object?>?> loadBackup() async {
  await _queue;
  final work = await _work();
  final fromWork = await _tryRead(work);
  if (fromWork != null) return fromWork;
  // current.json yo'q yoki buzilgan: keyingi saqlashdan oldin nusxa olinadi.
  await preserveCopy(work);
  await preserveCopy(File('${work.path}.bak'));
  final bak = File('${work.path}.bak');
  final copies = <File>[
    ...(await _snapDir()).listSync().whereType<File>(),
    ..._rescuesOf(work),
    ..._rescuesOf(bak),
  ]..sort((a, b) => _stampMs(b).compareTo(_stampMs(a)));
  // Oldin saqlangan ishchi nusxa bo'lganmi (yangi o'rnatishda bularning hech biri yo'q).
  final hadWork = await work.exists() || await bak.exists() || copies.isNotEmpty;
  // Zaxiradan olingan nusxa eskirgan bo'lishi mumkin: sinxron buni bilishi shart.
  Map<String, Object?> mark(Map<String, Object?> m) => hadWork ? (m..[kRecoveredMark] = true) : m;
  final fromBak = await _tryRead(bak);
  if (fromBak != null) return mark(fromBak);
  for (final f in copies) {
    final m = await _tryRead(f);
    if (m != null) return mark(m);
  }
  final files = (await _dir())
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList()
    ..sort((a, b) => b.path.compareTo(a.path));
  for (final f in files) {
    final m = await _tryRead(f);
    if (m != null) return mark(m);
  }
  if (hadWork) throw const FormatException('Saqlangan ma’lumot o’qilmadi');
  return null;
}

String _encodeEnv(Map<String, Object?> env) => jsonEncode(env);

Future<void> _queue = Future.value();
Map<String, Object?>? _pendingEnv;
Completer<void>? _pendingDone;

/// Saqlash: ketma-ket tez o'zgarishlar bitta yozuvga birlashtiriladi (oxirgi holat yoziladi),
/// JSON kodlash alohida oqimda bajariladi, yozuv atomik (.tmp → .bak → almashtirish).
Future<void> saveWork(Map<String, Object?> env) => Perf.op('saveWork', () => _saveWork(env));

Future<void> _saveWork(Map<String, Object?> env) {
  _pendingEnv = env;
  final existing = _pendingDone;
  if (existing != null) return existing.future;
  final done = Completer<void>();
  _pendingDone = done;
  _queue = _queue.then((_) async {
    final latest = _pendingEnv!;
    _pendingEnv = null;
    _pendingDone = null;
    try {
      final text = await compute(_encodeEnv, latest);
      final work = await _work();
      final tmp = File('${work.path}.tmp');
      final raf = await tmp.open(mode: FileMode.write);
      try {
        await raf.writeString(text);
        await raf.flush();
      } finally {
        await raf.close();
      }
      final bak = File('${work.path}.bak');
      if (await work.exists()) {
        if (await bak.exists()) await bak.delete();
        await work.rename(bak.path);
      }
      await tmp.rename(work.path);
      await _dailySnapshot(work);
      done.complete();
    } catch (e, st) {
      done.completeError(e, st);
    }
  }).catchError((Object e, StackTrace st) { AppLog.error(e, st, 'original_import.save'); });
  return done.future;
}

String _dayStamp(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

/// Kuniga bitta nusxa, oxirgi 14 tasi saqlanadi (joy cheklangan).
Future<void> _dailySnapshot(File work) async {
  try {
    final dir = await _snapDir();
    final snap = File('${dir.path}/snap_${_dayStamp(DateTime.now())}.json');
    if (!await snap.exists()) {
      await work.copy(snap.path);
    }
    final all = dir.listSync().whereType<File>().where((f) => f.path.contains('snap_')).toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    for (final old in all.skip(14)) {
      await old.delete();
    }
  } catch (err, stack) { AppLog.error(err, stack); }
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
  // Import ishchi nusxaga aylanadi, aks holda eski `.bak` o'qilib qoladi.
  await File('$base.json').copy(work.path);
  await _pruneOld();
  return stats;
}

/// Import va eski tahrirlangan nusxalardan faqat oxirgi 2 tasi qoladi.
Future<void> _pruneOld() async {
  try {
    final files = (await _dir()).listSync().whereType<File>().toList();
    for (final ext in ['.json', '.edited-old']) {
      final group = files.where((f) => f.path.endsWith(ext)).toList()..sort((a, b) => b.path.compareTo(a.path));
      for (final old in group.skip(2)) {
        await old.delete();
      }
    }
  } catch (err, stack) { AppLog.error(err, stack); }
}

/// Kunlik nusxalar, eng yangisi birinchi.
Future<List<File>> listSnapshots() async =>
    (await _snapDir()).listSync().whereType<File>().where((f) => f.path.contains('snap_')).toList()
      ..sort((a, b) => b.path.compareTo(a.path));

/// Tanlangan nusxani o'qiydi; avval joriy holat asrab qo'yiladi.
Future<Map<String, Object?>?> readSnapshot(File f) async {
  final env = await _tryRead(f);
  if (env != null) await preserveWork();
  return env;
}
