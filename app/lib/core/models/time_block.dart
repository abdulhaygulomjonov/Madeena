// `data['acts']` va `data['blocks']` yozuvlarining tipli ko'rinishi.
// Saqlash formati o'zgarmagan; bu sinflar faqat o'qish uchun. Buzilgan maydonlar
// ilovani yiqitmaydi.

import 'keys.dart';
int _int(Object? v, [int def = 0]) {
  if (v is num) return v.toInt();
  return int.tryParse('$v') ?? def;
}

/// Faoliyat: `{id, n, i, c}`.
class Activity {
  /// Saqlangan `id` o'z holicha (bloklardagi `a` bilan solishtiriladi).
  final Object? rawId;
  final String name;
  final String icon;

  /// Rang (`#rrggbb`); yaroqsiz bo'lsa ekranda standart rang ishlatiladi.
  final String? color;

  const Activity({this.rawId, required this.name, this.icon = 'dot', this.color});

  /// Topilmagan faoliyat o'rniga.
  static const unknown = Activity(rawId: 0, name: 'Noma’lum', color: '#607d8b');

  factory Activity.fromMap(Map<dynamic, dynamic> m) => Activity(
        rawId: m[K.id],
        name: '${m[K.n]}',
        icon: '${m[K.i] ?? 'dot'}',
        color: m[K.c]?.toString(),
      );

  static List<Activity> listFrom(Object? raw) => [
        if (raw is List)
          for (final r in raw)
            if (r is Map) Activity.fromMap(r),
      ];
}

/// Takrorlash chegarasi: `{t: 'none'|'date'|'count', v}`.
class RepeatLimit {
  final String? type;
  final String value;

  /// `count` chegarasidagi marta soni (yaroqsiz yoki 0 bo'lsa 1).
  final int count;

  const RepeatLimit({this.type, this.value = '', this.count = 1});

  factory RepeatLimit.fromMap(Map<dynamic, dynamic> m) {
    final n = _int(m[K.v], 1);
    return RepeatLimit(type: m[K.t]?.toString(), value: '${m[K.v] ?? ''}', count: n == 0 ? 1 : n);
  }

  bool get isNone => type == 'none' || value.isEmpty;
}

/// Takrorlash qoidasi (`rp`): `{t, n, wd, mo, lim}`.
class RepeatRule {
  /// `day` | `week` | `month` | `year`.
  final String type;

  /// Har nechanchi davrda (kamida 1).
  final int every;

  /// Hafta kunlari, 0 = yakshanba.
  final List<int> weekdays;
  final String? monthMode;
  final RepeatLimit? limit;

  const RepeatRule({
    required this.type,
    this.every = 1,
    this.weekdays = const [],
    this.monthMode,
    this.limit,
  });

  factory RepeatRule.fromMap(Map<dynamic, dynamic> m) {
    final n = _int(m[K.n], 1);
    final wd = m[K.wd];
    final lim = m[K.lim];
    return RepeatRule(
      type: '${m[K.t]}',
      every: n < 1 ? 1 : n,
      weekdays: [
        if (wd is List)
          for (final x in wd) _int(x),
      ],
      monthMode: m[K.mo]?.toString(),
      limit: lim is Map ? RepeatLimit.fromMap(lim) : null,
    );
  }
}

/// Vaqt bloki: `{id, a, d, s, e, title, desc, rp?, rep?, n?}`.
class TimeBlock {
  final Object? rawId;
  final Object? activityId;

  /// Boshlanish sanasi `YYYY-MM-DD`.
  final String date;
  final String? start;
  final String? end;
  final String title;
  final String description;
  final RepeatRule? repeat;

  /// Eski format: `none` | `daily` | `weekdays` | `weekly` | `rp`.
  final String? legacyRepeat;

  /// Necha daqiqa oldin eslatish; eslatma yo'q bo'lsa `null`.
  final int? reminderMinutes;

  /// Asl yozuv (o'zgartirish va eski funksiyalar uchun).
  final Map<dynamic, dynamic> raw;

  const TimeBlock._({
    required this.rawId,
    required this.activityId,
    required this.date,
    required this.start,
    required this.end,
    required this.title,
    required this.description,
    required this.repeat,
    required this.legacyRepeat,
    required this.reminderMinutes,
    required this.raw,
  });

  factory TimeBlock.fromMap(Map<dynamic, dynamic> m) {
    final rp = m[K.rp];
    final n = m[K.n];
    final minutes = n == null || n == '' ? -1 : _int(n, -1);
    return TimeBlock._(
      rawId: m[K.id],
      activityId: m[K.a],
      date: '${m[K.d]}',
      start: m[K.s]?.toString(),
      end: m[K.e]?.toString(),
      title: '${m[K.title] ?? ''}',
      description: '${m[K.desc] ?? ''}',
      repeat: rp is Map ? RepeatRule.fromMap(rp) : null,
      legacyRepeat: m[K.rep]?.toString(),
      reminderMinutes: minutes < 0 ? null : minutes,
      raw: m,
    );
  }

  /// Boshlanish va tugash `HH:mm` ko'rinishida bormi.
  bool get hasTimes => (start?.contains(':') ?? false) && (end?.contains(':') ?? false);

  static List<TimeBlock> listFrom(Object? raw) => [
        if (raw is List)
          for (final r in raw)
            if (r is Map) TimeBlock.fromMap(r),
      ];
}
