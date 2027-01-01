/// Eski `data['tasks']` yozuvi (`{t, g, s, d, x}`). Faqat Timeline'ga
/// ko'chirishda o'qiladi.
import 'keys.dart';
class LegacyTask {
  final String title;
  final String section;
  final String time;
  final String date;
  final bool done;

  const LegacyTask({
    required this.title,
    required this.section,
    this.time = '',
    this.date = '',
    this.done = false,
  });

  static const _sections = {
    -5: 'before_fajr',
    0: 'fajr',
    1: 'dhuhr',
    2: 'asr',
    3: 'maghrib',
    4: 'isha',
    5: 'after_isha',
  };

  /// Nomi bo'sh yoki Map bo'lmagan yozuv uchun `null`.
  static LegacyTask? fromRaw(Object? r) {
    if (r is! Map) return null;
    final title = '${r[K.t] ?? ''}'.trim();
    if (title.isEmpty) return null;
    final g = r[K.g];
    final first = g is List && g.isNotEmpty ? g.first : null;
    final time = '${r[K.s] ?? ''}';
    final date = '${r[K.d] ?? ''}';
    return LegacyTask(
      title: title,
      section: _sections[first is num ? first.toInt() : null] ?? 'before_fajr',
      time: RegExp(r'^\d{1,2}:\d{2}$').hasMatch(time) ? time : '',
      date: date.length == 10 ? date : '',
      done: r[K.x] == true,
    );
  }
}
