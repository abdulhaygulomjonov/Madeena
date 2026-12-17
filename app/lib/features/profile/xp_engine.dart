// Profil bo'limi: ball (XP), daraja, seriya va davr statistikasi.
// Toza Dart (UI yo'q) — testlash oson. Manba: Fokus seanslari (`ses`) va bekor qilinganlar (`can`).
import 'dart:math';

/// Sessiya to'liq tugasa beriladigan qo'shimcha ball ulushi (+10 %).
const double kCompleteBonus = 0.10;

/// Bekor qilish jarimasi: rejalashtirilgan daqiqaning 20 %, kamida 1, ko'pi bilan 30 ball.
const double kCancelPenaltyRate = 0.20;
const int kCancelPenaltyMin = 1;
const int kCancelPenaltyMax = 30;

/// Seans boshlangach shuncha soniyagacha to'xtatilsa jarima yo'q (tasodifan bosilgan holat).
const int kCancelGraceSeconds = 60;

/// Kunlik maqsad (daqiqa) boshlang'ich qiymati.
const int kDefaultDailyGoal = 25;

/// Reytingga yuboriladigan eng katta qiymatlar (`firestore.rules` `validPer` bilan bir xil).
const int kLbMaxDayXp = 1600;
const int kLbMaxWeekXp = 7 * kLbMaxDayXp;
const int kLbMaxMonthXp = 31 * kLbMaxDayXp;

int _i(Object? v, [int def = 0]) => v is num ? v.toInt() : def;

class XpLevel {
  final String name;
  final int from; // shu darajaga kerakli minimal ball
  final int color; // 0xAARRGGBB
  const XpLevel(this.name, this.from, this.color);
}

/// Boshlovchi → Sabrli → Mohir → Ustoz. 1 ball ≈ 1 daqiqa fokus.
const kXpLevels = <XpLevel>[
  XpLevel('Boshlovchi', 0, 0xFFC8804E),
  XpLevel('Sabrli', 300, 0xFF2FB5A0),
  XpLevel('Mohir', 1500, 0xFF8E6CEF),
  XpLevel('Ustoz', 6000, 0xFFE0A526),
];

int levelIndexFor(int xp) {
  var idx = 0;
  for (var i = 0; i < kXpLevels.length; i++) {
    if (xp >= kXpLevels[i].from) idx = i;
  }
  return idx;
}

/// Joriy daraja ichidagi ilgarilash (0..1). Oxirgi darajada 1.
double levelProgressFor(int xp) {
  final i = levelIndexFor(xp);
  if (i >= kXpLevels.length - 1) return 1;
  final a = kXpLevels[i].from, b = kXpLevels[i + 1].from;
  return ((xp - a) / (b - a)).clamp(0.0, 1.0).toDouble();
}

/// Keyingi darajagacha qolgan ball (oxirgi darajada null).
int? xpToNextLevel(int xp) {
  final i = levelIndexFor(xp);
  return i >= kXpLevels.length - 1 ? null : kXpLevels[i + 1].from - xp;
}

/// Bitta seans uchun ball: har daqiqa = 1 ball; taymer to'liq tugagan bo'lsa +10 %.
/// Sekundomer seansi (`sw`) bonus olmaydi — u qo'lda yakunlanadi.
int sessionGain(Map<String, dynamic> s) {
  final m = _i(s['m']);
  if (m <= 0) return 0;
  final bonus = _i(s['sw']) == 1 ? 0 : (m * kCompleteBonus).round();
  return m + bonus;
}

/// Bekor qilingan seans jarimasi (ball).
int cancelPenalty(Map<String, dynamic> c) {
  final planned = _i(c['m']);
  if (planned <= 0) return 0;
  return (planned * kCancelPenaltyRate).round().clamp(kCancelPenaltyMin, kCancelPenaltyMax).toInt();
}

enum XpPeriod { today, week, month }

DateTime _u(DateTime d) => DateTime.utc(d.year, d.month, d.day);
DateTime _mondayOf(DateTime d) => DateTime.utc(d.year, d.month, d.day - (d.weekday - 1));
String _two(int n) => n.toString().padLeft(2, '0');
String _ymd(DateTime d) => '${d.year}${_two(d.month)}${_two(d.day)}';

/// Reyting hujjatidagi davr kaliti: kun `d20261213`, hafta (dushanba sanasi) `w20261207`, oy `m202612`.
String periodId(XpPeriod p, DateTime now) => switch (p) {
      XpPeriod.today => 'd${_ymd(now)}',
      XpPeriod.week => 'w${_ymd(_mondayOf(now))}',
      XpPeriod.month => 'm${now.year}${_two(now.month)}',
    };

class XpSummary {
  final int totalXp, todayXp, weekXp, monthXp;
  final int sessionCount, totalMinutes, todayMinutes;
  final int longestSession; // daqiqa
  final int bestDayMinutes;
  final DateTime? bestDay;
  final int currentStreak, longestStreak, goalDays;
  final int goal;
  final bool earlyBird;
  final int cancelCount;
  final List<int> hourXp; // bugun, 24 ta
  final List<int> weekXpDays; // dushanba..yakshanba
  final List<int> monthXpDays; // 1..oxirgi kun
  final DateTime now;

  const XpSummary({
    required this.totalXp,
    required this.todayXp,
    required this.weekXp,
    required this.monthXp,
    required this.sessionCount,
    required this.totalMinutes,
    required this.todayMinutes,
    required this.longestSession,
    required this.bestDayMinutes,
    required this.bestDay,
    required this.currentStreak,
    required this.longestStreak,
    required this.goalDays,
    required this.goal,
    required this.earlyBird,
    required this.cancelCount,
    required this.hourXp,
    required this.weekXpDays,
    required this.monthXpDays,
    required this.now,
  });

  double get totalHours => totalMinutes / 60;
  int get levelIndex => levelIndexFor(totalXp);
  XpLevel get level => kXpLevels[levelIndex];
  double get levelProgress => levelProgressFor(totalXp);
  bool get goalMetToday => todayMinutes >= goal;

  int xpFor(XpPeriod p) => switch (p) {
        XpPeriod.today => todayXp,
        XpPeriod.week => weekXp,
        XpPeriod.month => monthXp,
      };

  /// Grafik ustunlari: bugun — 24 soat, hafta — 7 kun, oy — oy kunlari. Manfiylar 0 ga tenglanadi.
  List<int> barsFor(XpPeriod p) {
    final src = switch (p) {
      XpPeriod.today => hourXp,
      XpPeriod.week => weekXpDays,
      XpPeriod.month => monthXpDays,
    };
    return [for (final v in src) max(0, v)];
  }

  /// Reyting hujjatiga yoziladigan `per` xaritasi (faqat 0 dan katta qiymatlar).
  Map<String, int> perMap() {
    final out = <String, int>{};
    for (final p in XpPeriod.values) {
      final v = xpFor(p);
      final cap = switch (p) {
        XpPeriod.today => kLbMaxDayXp,
        XpPeriod.week => kLbMaxWeekXp,
        XpPeriod.month => kLbMaxMonthXp,
      };
      // Chegaradan oshsa server butun yozuvni rad etadi, shuning uchun qisqartiramiz.
      if (v > 0) out[periodId(p, now)] = min(v, cap);
    }
    return out;
  }
}

class XpEngine {
  XpEngine._();

  static XpSummary compute({
    required List<Map<String, dynamic>> sessions,
    required List<Map<String, dynamic>> cancels,
    int goal = kDefaultDailyGoal,
    DateTime? now,
  }) {
    final n = now ?? DateTime.now();
    final today = _u(n);
    final xpByDay = <DateTime, int>{};
    final minsByDay = <DateTime, int>{};
    final hourXp = List<int>.filled(24, 0);
    var total = 0, count = 0, mins = 0, longest = 0;
    var early = false;

    for (final s in sessions) {
      final t = DateTime.fromMillisecondsSinceEpoch(_i(s['t']));
      final m = _i(s['m']);
      final gain = sessionGain(s);
      final k = _u(t);
      xpByDay[k] = (xpByDay[k] ?? 0) + gain;
      minsByDay[k] = (minsByDay[k] ?? 0) + m;
      total += gain;
      mins += m;
      count++;
      longest = max(longest, m);
      if (k == today) hourXp[t.hour] += gain;
      final start = t.subtract(Duration(minutes: m));
      if (m >= 5 && start.hour >= 3 && start.hour < 6) early = true;
    }

    var cancelCount = 0;
    for (final c in cancels) {
      final t = DateTime.fromMillisecondsSinceEpoch(_i(c['t']));
      final pen = cancelPenalty(c);
      if (pen == 0) continue;
      final k = _u(t);
      xpByDay[k] = (xpByDay[k] ?? 0) - pen;
      total -= pen;
      cancelCount++;
      if (k == today) hourXp[t.hour] -= pen;
    }

    int sumDays(DateTime from, int days) {
      var s = 0;
      for (var i = 0; i < days; i++) {
        s += xpByDay[DateTime.utc(from.year, from.month, from.day + i)] ?? 0;
      }
      return max(0, s);
    }

    final monday = _mondayOf(n);
    final weekDays = [
      for (var i = 0; i < 7; i++) xpByDay[DateTime.utc(monday.year, monday.month, monday.day + i)] ?? 0,
    ];
    final dim = DateTime.utc(n.year, n.month + 1, 0).day;
    final monthDays = [
      for (var i = 1; i <= dim; i++) xpByDay[DateTime.utc(n.year, n.month, i)] ?? 0,
    ];

    // Eng yaxshi kun va kunlik maqsad seriyalari.
    var bestMins = 0;
    DateTime? bestDay;
    var goalDays = 0;
    final goalSet = <DateTime>{};
    minsByDay.forEach((k, v) {
      if (v > bestMins) {
        bestMins = v;
        bestDay = k;
      }
      if (v >= goal) {
        goalDays++;
        goalSet.add(k);
      }
    });

    var longestStreak = 0, run = 0;
    DateTime? prev;
    for (final k in goalSet.toList()..sort()) {
      run = prev != null && k.difference(prev).inDays == 1 ? run + 1 : 1;
      longestStreak = max(longestStreak, run);
      prev = k;
    }

    // Joriy seriya: bugun maqsad bajarilmagan bo'lsa ham kechagidan davom etadi.
    var cur = 0;
    var day = today;
    if (!goalSet.contains(day)) day = DateTime.utc(day.year, day.month, day.day - 1);
    while (goalSet.contains(day)) {
      cur++;
      day = DateTime.utc(day.year, day.month, day.day - 1);
    }

    return XpSummary(
      totalXp: max(0, total),
      todayXp: max(0, xpByDay[today] ?? 0),
      weekXp: sumDays(monday, 7),
      monthXp: sumDays(DateTime.utc(n.year, n.month, 1), dim),
      sessionCount: count,
      totalMinutes: mins,
      todayMinutes: minsByDay[today] ?? 0,
      longestSession: longest,
      bestDayMinutes: bestMins,
      bestDay: bestDay,
      currentStreak: cur,
      longestStreak: max(longestStreak, cur),
      goalDays: goalDays,
      goal: goal,
      earlyBird: early,
      cancelCount: cancelCount,
      hourXp: hourXp,
      weekXpDays: weekDays,
      monthXpDays: monthDays,
      now: n,
    );
  }
}
