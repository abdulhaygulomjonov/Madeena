/// Takrorlanish modeli (`rp` in `block-07.js`): kun / hafta / oy / yil, hafta kunlari, limit.
class RepeatRule {
  final String type; // 'none' | 'day' | 'week' | 'month' | 'year'
  final int interval; // rn
  final List<int> weekdays; // 1=Mon..7=Sun
  final String endType; // 'none' | 'date' | 'count'
  final String? endDate;
  final int? maxCount;

  const RepeatRule({
    this.type = 'none',
    this.interval = 1,
    this.weekdays = const [],
    this.endType = 'none',
    this.endDate,
    this.maxCount,
  });

  Map<String, dynamic> toJson() => {
        't': type,
        'n': interval,
        'w': weekdays,
        'et': endType,
        if (endDate != null) 'ed': endDate,
        if (maxCount != null) 'ec': maxCount,
      };

  factory RepeatRule.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const RepeatRule();
    return RepeatRule(
      type: j['t']?.toString() ?? 'none',
      interval: (j['n'] as num?)?.toInt() ?? 1,
      weekdays: ((j['w'] as List?) ?? []).map((e) => (e as num).toInt()).toList(),
      endType: j['et']?.toString() ?? 'none',
      endDate: j['ed']?.toString(),
      maxCount: (j['ec'] as num?)?.toInt(),
    );
  }

  bool occursOn(DateTime start, DateTime target) {
    final s = DateTime(start.year, start.month, start.day);
    final t = DateTime(target.year, target.month, target.day);
    if (t.isBefore(s)) return false;
    if (endType == 'date' && endDate != null) {
      final end = DateTime.tryParse(endDate!);
      if (end != null && t.isAfter(end)) return false;
    }
    final diffDays = t.difference(s).inDays;
    switch (type) {
      case 'none':
        return diffDays == 0;
      case 'day':
        return diffDays % interval.clamp(1, 365) == 0;
      case 'week':
        final weeks = diffDays ~/ 7;
        if (weeks % interval.clamp(1, 52) != 0) return false;
        return weekdays.isEmpty ? t.weekday == s.weekday : weekdays.contains(t.weekday);
      case 'month':
        final months = (t.year - s.year) * 12 + (t.month - s.month);
        return months % interval.clamp(1, 12) == 0 && t.day == s.day;
      case 'year':
        final years = t.year - s.year;
        return years % interval.clamp(1, 10) == 0 && t.month == s.month && t.day == s.day;
      default:
        return diffDays == 0;
    }
  }
}
