/// `data['dates']` yozuvining tipli ko'rinishi. Saqlash formati o'zgarmagan:
/// `{id, t, d, rd?, rt?}`.
import 'keys.dart';
class DateItem {
  final int id;

  /// Saqlangan `id` o'z holicha (bildirishnoma kaliti shundan yasaladi).
  final Object? rawId;
  final String title;
  final String dateIso;
  final int? remindDays;
  final String? remindTime;

  const DateItem({
    required this.id,
    required this.title,
    required this.dateIso,
    this.rawId,
    this.remindDays,
    this.remindTime,
  });

  static int idOf(Map<Object?, Object?> m) {
    final v = m[K.id];
    return v is num ? v.toInt() : 0;
  }

  factory DateItem.fromMap(Map<Object?, Object?> m) {
    final rd = m[K.rd];
    return DateItem(
      id: idOf(m),
      rawId: m[K.id],
      title: '${m[K.t] ?? ''}',
      dateIso: '${m[K.d] ?? ''}',
      remindDays: rd is num ? rd.toInt() : null,
      remindTime: m[K.rt]?.toString(),
    );
  }

  /// Ro'yxatdagi Map bo'lmagan (buzilgan) yozuvlar tashlab yuboriladi.
  static List<DateItem> listFrom(Object? raw) => [
        if (raw is List)
          for (final r in raw)
            if (r is Map) DateItem.fromMap(r),
      ];

  Map<String, Object?> toMap() => {
        K.id: id,
        K.t: title,
        K.d: dateIso,
        if (remindDays != null) K.rd: remindDays,
        if (remindDays != null) K.rt: remindTime,
      };

  /// Kalendarda belgilash uchun `y-m-d` (nolsiz). Sana yaroqsiz bo'lsa `null`.
  String? get calendarKey {
    final p = dateIso.split('-');
    if (p.length != 3) return null;
    final y = int.tryParse(p[0]), m = int.tryParse(p[1]), d = int.tryParse(p[2]);
    return y == null || m == null || d == null ? null : '$y-$m-$d';
  }

  /// Eslatma vaqti. Eslatma yoqilmagan yoki sana yaroqsiz bo'lsa `null`.
  DateTime? get reminderAt {
    final days = remindDays;
    final dt = DateTime.tryParse(dateIso);
    if (days == null || dt == null) return null;
    final parts = (remindTime ?? '09:00').split(':');
    return DateTime(
      dt.year,
      dt.month,
      dt.day,
      int.tryParse(parts[0]) ?? 9,
      parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
    ).subtract(Duration(days: days));
  }
}
