import '../../core/models/keys.dart';
import '../../core/app_log.dart';
import 'dart:convert';
import '../../core/storage/prefs_store.dart';

/// "Maxsus bildirishnoma": foydalanuvchi yozgan matn belgilangan vaqtlarda har kuni
/// bildirishnoma bo'lib keladi va to'liq ko'rinadi.
class Memo {
  final int id;
  final String text;
  final List<String> times; // "HH:mm", saralangan
  final bool on;
  const Memo({required this.id, required this.text, required this.times, this.on = true});

  Memo copyWith({String? text, List<String>? times, bool? on}) =>
      Memo(id: id, text: text ?? this.text, times: times ?? this.times, on: on ?? this.on);

  Map<String, dynamic> toJson() => {K.id: id, K.text: text, K.times: times, K.on: on ? 1 : 0};

  static Memo? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j[K.id];
    if (id is! num) return null;
    final ts = <String>{
      for (final t in (j[K.times] as List? ?? const []))
        if (RegExp(r'^\d{1,2}:\d{2}$').hasMatch('$t')) _norm('$t'),
    }.toList()
      ..sort();
    return Memo(id: id.toInt(), text: '${j[K.text] ?? ''}', times: ts, on: j[K.on] == 1 || j[K.on] == true);
  }

  static String _norm(String t) {
    final p = t.split(':');
    return '${p[0].padLeft(2, '0')}:${p[1]}';
  }
}

/// Eng ko'pi bilan shuncha vaqt (bir kunda) bitta bildirishnomaga qo'shiladi.
const kMemoMaxTimes = 1440;

class MemoStore {
  static const key = 'nd-memos';
  final PrefsStore _prefs;
  MemoStore(this._prefs);

  List<Memo> load() {
    try {
      final v = jsonDecode(_prefs.getString(key) ?? '[]');
      if (v is List) return [for (final e in v) if (Memo.fromJson(e) != null) Memo.fromJson(e)!];
    } catch (err, stack) { AppLog.error(err, stack); }
    return [];
  }

  Future<void> save(List<Memo> list) =>
      _prefs.setString(key, jsonEncode([for (final m in list) m.toJson()]));

  /// Yangi yoki mavjud eslatmani saqlaydi (id == 0 bo'lsa yangi).
  Future<void> upsert(Memo m) async {
    final list = load();
    final id = m.id == 0 ? DateTime.now().millisecondsSinceEpoch : m.id;
    final saved = Memo(id: id, text: m.text.trim(), times: ([...m.times]..sort()), on: m.on);
    final i = list.indexWhere((e) => e.id == id);
    if (i >= 0) {
      list[i] = saved;
    } else {
      list.add(saved);
    }
    await save(list);
  }

  Future<void> remove(int id) => save(load().where((m) => m.id != id).toList());

  Future<void> setOn(int id, bool on) =>
      save([for (final m in load()) m.id == id ? m.copyWith(on: on) : m]);
}

/// "dan" – "gacha" oralig'ini `stepMin` daqiqa qadam bilan to'ldiradi.
List<String> memoRange(int fromMin, int toMin, int stepMin) {
  final out = <String>[];
  if (stepMin <= 0 || toMin < fromMin) return out;
  for (var x = fromMin; x <= toMin && out.length < kMemoMaxTimes; x += stepMin) {
    out.add('${(x ~/ 60).toString().padLeft(2, '0')}:${(x % 60).toString().padLeft(2, '0')}');
  }
  return out;
}
