import '../../core/utils/json_read.dart';
import '../../core/models/keys.dart';
import '../../app/l10n/strings_uz.dart';
import '../../core/utils/hijri_date.dart';

class TimelineItem {
  final String id;
  final String section; // 'before_fajr' | 'fajr' | 'dhuhr' | 'asr' | 'maghrib' | 'isha' | 'after_isha'
  final String title;
  final String subtitle;
  final bool isPrayer;
  final bool done;

  /// Takrorlanadigan hafta kunlari (1 = dushanba ... 7 = yakshanba). Bo'sh bo'lsa — har kuni.
  final List<int> days;

  /// Oyning takrorlanadigan kunlari (1..31). Bo'sh bo'lsa — oy kunlari bo'yicha cheklov yo'q.
  final List<int> mdays;

  /// Hijriy oyning takrorlanadigan kunlari (1..30).
  final List<int> hmdays;

  /// Davomiyligi (daqiqa). 0 — ko'rsatilmagan.
  final int dur;

  /// Eslatma: vaqtidan necha daqiqa oldin. -1 — eslatma yo'q, 0 — aynan vaqtida.
  final int rem;

  /// Bir martalik vazifa sanasi ('YYYY-MM-DD'). Bo'sh bo'lsa — takrorlanadi (days/mdays bo'yicha).
  final String date;

  const TimelineItem({
    required this.id,
    required this.section,
    required this.title,
    this.subtitle = '',
    this.isPrayer = false,
    this.done = false,
    this.days = const [],
    this.mdays = const [],
    this.hmdays = const [],
    this.dur = 0,
    this.rem = -1,
    this.date = '',
  });

  static String isoDay(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Bir martalik vazifaning sanasi o'tib ketganmi.
  bool isPastOnce(DateTime d) => date.isNotEmpty && date.compareTo(isoDay(d)) < 0;

  /// Tugash vaqti (boshlanish + davomiylik), bo'lmasa bo'sh.
  String get endTime {
    final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(subtitle);
    if (m == null || dur <= 0) return '';
    final total = (int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!) + dur) % (24 * 60);
    return '${(total ~/ 60).toString().padLeft(2, '0')}:${(total % 60).toString().padLeft(2, '0')}';
  }

  /// Shu sanada vazifa jadvalda ko'rinadimi.
  bool runsOn(DateTime d) {
    if (isPrayer) return true;
    if (date.isNotEmpty) return date == isoDay(d);
    if (days.isEmpty && mdays.isEmpty && hmdays.isEmpty) return true;
    return days.contains(d.weekday) ||
        mdays.contains(d.day) ||
        (hmdays.isNotEmpty && hmdays.contains(HijriDate.fromGregorian(d).day));
  }

  TimelineItem copyWith({bool? done, String? section, String? title, String? subtitle, List<int>? days, List<int>? mdays}) =>
      TimelineItem(
        id: id,
        section: section ?? this.section,
        title: title ?? this.title,
        subtitle: subtitle ?? this.subtitle,
        isPrayer: isPrayer,
        done: done ?? this.done,
        days: days ?? this.days,
        mdays: mdays ?? this.mdays,
        hmdays: hmdays,
        dur: dur,
        rem: rem,
        date: date,
      );

  Map<String, Object?> toJson() => {
        K.id: id,
        K.sec: section,
        K.t: title,
        K.u: subtitle,
        K.pr: isPrayer ? 1 : 0,
        K.x: done ? 1 : 0,
        if (days.isNotEmpty) K.d: days,
        if (mdays.isNotEmpty) K.md: mdays,
        if (hmdays.isNotEmpty) K.hmd: hmdays,
        if (dur > 0) K.dur: dur,
        if (rem >= 0) K.rem: rem,
        if (date.isNotEmpty) K.dt: date,
      };

  factory TimelineItem.fromJson(Map<String, Object?> j) => TimelineItem(
        id: j[K.id]?.toString() ?? '',
        section: j[K.sec]?.toString() ?? 'before_fajr',
        title: j[K.t]?.toString() ?? '',
        subtitle: j[K.u]?.toString() ?? '',
        isPrayer: j[K.pr] == 1,
        done: j[K.x] == 1,
        days: [
          if (j[K.d] is List)
            for (final x in (asList(j[K.d]) ?? const []))
              if (x is num && x >= 1 && x <= 7) x.toInt(),
        ],
        mdays: [
          if (j[K.md] is List)
            for (final x in (asList(j[K.md]) ?? const []))
              if (x is num && x >= 1 && x <= 31) x.toInt(),
        ],
        hmdays: [
          if (j[K.hmd] is List)
            for (final x in (asList(j[K.hmd]) ?? const []))
              if (x is num && x >= 1 && x <= 30) x.toInt(),
        ],
        dur: asNum(j[K.dur])?.toInt() ?? 0,
        rem: asNum(j[K.rem])?.toInt() ?? -1,
        date: j[K.dt]?.toString() ?? '',
      );
}

/// Authoritative prayer-time timeline order (from `block-07.js`):
/// 1. Bomdoddan avval (no header/button)
/// 2. Bomdod -> 3. Peshin -> 4. Asr -> 5. Shom -> 6. Xufton
/// 7. Xuftondan so'ng
const List<(String, String)> kPrayerSections = [
  ('before_fajr', StringsUz.secBeforeFajr),
  ('fajr', StringsUz.secFajr),
  ('dhuhr', StringsUz.secDhuhr),
  ('asr', StringsUz.secAsr),
  ('maghrib', StringsUz.secMaghrib),
  ('isha', StringsUz.secIsha),
  ('after_isha', StringsUz.secAfterIsha),
];
