import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/router.dart';
import 'package:madeena_app/features/profile/achievements.dart';
import 'package:madeena_app/features/profile/leaderboard_service.dart';
import 'package:madeena_app/features/profile/xp_engine.dart';

int _ms(int m, int d, int h) => DateTime(2026, m, d, h).millisecondsSinceEpoch;

void main() {
  final now = DateTime(2026, 12, 13, 15); // yakshanba

  test('seans balli: daqiqa + 10 % bonus, sekundomer bonussiz', () {
    expect(sessionGain({'m': 25}), 28);
    expect(sessionGain({'m': 30, 'sw': 1}), 30);
    expect(sessionGain({'m': 0}), 0);
  });

  test('bekor qilish jarimasi 20 %, kamida 1, ko‘pi bilan 30', () {
    expect(cancelPenalty({'m': 25}), 5);
    expect(cancelPenalty({'m': 2}), 1);
    expect(cancelPenalty({'m': 300}), 30);
    expect(cancelPenalty({'m': 0}), 0);
  });

  test('darajalar: Boshlovchi → Sabrli → Mohir → Ustoz', () {
    expect([for (final l in kXpLevels) l.name], ['Boshlovchi', 'Sabrli', 'Mohir', 'Ustoz']);
    expect(levelIndexFor(0), 0);
    expect(levelIndexFor(299), 0);
    expect(levelIndexFor(300), 1);
    expect(levelIndexFor(1500), 2);
    expect(levelIndexFor(6000), 3);
    expect(levelProgressFor(150), 0.5);
    expect(xpToNextLevel(100), 200);
    expect(xpToNextLevel(6000), isNull);
  });

  group('XpEngine.compute', () {
    final sessions = [
      {'t': _ms(12, 13, 10), 'm': 25},
      {'t': _ms(12, 13, 12), 'm': 30, 'sw': 1},
      {'t': _ms(12, 12, 12), 'm': 40},
      {'t': _ms(12, 11, 12), 'm': 25},
      {'t': _ms(12, 1, 12), 'm': 10},
    ];
    final cancels = [
      {'t': _ms(12, 13, 11), 'm': 25, 'e': 10},
    ];

    test('bugun/hafta/oy/jami ballar jarimani hisobga oladi', () {
      final s = XpEngine.compute(sessions: sessions, cancels: cancels, now: now);
      expect(s.todayXp, 53); // 28 + 30 - 5
      expect(s.weekXp, 125); // + 44 + 28
      expect(s.monthXp, 136); // + 11
      expect(s.totalXp, 136);
      expect(s.sessionCount, 5);
      expect(s.totalMinutes, 130);
      expect(s.cancelCount, 1);
      expect(s.level.name, 'Boshlovchi');
    });

    test('rekordlar va seriya', () {
      final s = XpEngine.compute(sessions: sessions, cancels: cancels, now: now);
      expect(s.longestSession, 40);
      expect(s.bestDayMinutes, 55);
      expect(s.bestDay, DateTime.utc(2026, 12, 13));
      expect(s.currentStreak, 3);
      expect(s.longestStreak, 3);
      expect(s.goalDays, 3);
      expect(s.earlyBird, isFalse);
    });

    test('grafik ustunlari va reyting kalitlari', () {
      final s = XpEngine.compute(sessions: sessions, cancels: cancels, now: now);
      expect(s.barsFor(XpPeriod.week), [0, 0, 0, 0, 28, 44, 53]);
      expect(s.barsFor(XpPeriod.month).length, 31);
      expect(s.barsFor(XpPeriod.today)[11], 0); // manfiy ustun 0 ga tenglanadi
      expect(s.barsFor(XpPeriod.today)[10], 28);
      expect(periodId(XpPeriod.today, now), 'd20261213');
      expect(periodId(XpPeriod.week, now), 'w20261207');
      expect(periodId(XpPeriod.month, now), 'm202612');
      expect(s.perMap(), {'d20261213': 53, 'w20261207': 125, 'm202612': 136});
    });

    test('bugun maqsad bajarilmagan bo‘lsa seriya kechagidan davom etadi', () {
      final s = XpEngine.compute(sessions: sessions.sublist(2, 4), cancels: const [], now: now);
      expect(s.currentStreak, 2);
      expect(s.goalMetToday, isFalse);
    });

    test('ball hech qachon manfiy bo‘lmaydi', () {
      final s = XpEngine.compute(sessions: const [], cancels: cancels, now: now);
      expect(s.totalXp, 0);
      expect(s.todayXp, 0);
    });
  });

  test('erta tong yutug‘i: 06:00 dan oldin boshlangan seans', () {
    final s = XpEngine.compute(
      sessions: [
        {'t': DateTime(2026, 12, 13, 6, 10).millisecondsSinceEpoch, 'm': 30},
      ],
      cancels: const [],
      now: now,
    );
    expect(s.earlyBird, isTrue);
  });

  test('yutuqlar: id lar noyob, 7 kun streak va 100 soat bor', () {
    final ids = kAchievements.map((a) => a.id).toList();
    expect(ids.toSet().length, ids.length);
    expect(kAchievements.any((a) => a.name == '7 kun streak'), isTrue);
    expect(kAchievements.any((a) => a.name == '100 soat fokus'), isTrue);
    for (final a in kAchievements) {
      expect(kAchievementGroups, contains(a.group));
    }
  });

  test('do‘st kodi: barqaror, 10 belgi, normallashtiriladi', () {
    final c = LeaderboardService.codeFor('abc123');
    expect(c.length, 10);
    expect(LeaderboardService.codeFor('abc123'), c);
    expect(LeaderboardService.codeFor('abc124'), isNot(c));
    expect(LeaderboardService.normalizeCode(LeaderboardService.prettyCode(c).toLowerCase()), c);
    expect(LeaderboardService.normalizeCode('xyz'), isNull);
  });

  test('Profil bo‘limi pastki menyuda bor va reyting qoidalari repoda', () {
    expect(MainTab.values, contains(MainTab.profile));
    final nav = File('lib/core/widgets/bottom_nav.dart').readAsStringSync();
    expect(nav, contains('MainTab.profile'));
    final rules = File('firestore.rules').readAsStringSync();
    expect(rules, contains('match /leaderboard/{uid}'));
    expect(rules, contains('request.auth.uid == uid'));
  });
}
