import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/features/home/home_screen.dart';

import 'helpers/test_env.dart';

/// Vazifalar bo'limi Timeline bilan BIR manba (`homeTimelineProvider`) ishlatadi:
/// bu yerda qo'shish / bajarish / o'chirish shu notifier orqali o'tadi.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  TimelineItem byTitle(HomeTimelineNotifier n, String title) =>
      n.debugState.firstWhere((e) => e.title == title);

  test('yangi foydalanuvchida faqat 5 ta namoz bor va ular o‘chirilmaydi', () async {
    final (_, prefs) = await mockPrefs();
    final n = await makeTimeline(prefs);
    expect(n.debugState.where((e) => e.isPrayer), hasLength(5));
    expect(n.debugState.where((e) => !e.isPrayer), isEmpty);

    await n.remove('p_fajr');
    expect(n.debugState.where((e) => e.id == 'p_fajr'), hasLength(1));
  });

  test('add: vazifa qo‘shiladi va prefsga yoziladi', () async {
    final (_, prefs) = await mockPrefs();
    final n = await makeTimeline(prefs);
    await n.add(section: 'dhuhr', title: 'Kitob o‘qish', time: '13:30');

    final it = byTitle(n, 'Kitob o‘qish');
    expect(it.section, 'dhuhr');
    expect(it.subtitle, '13:30');
    expect(it.done, isFalse);
    expect(it.isPrayer, isFalse);
    expect(prefs.getString('home-timeline'), contains('Kitob o‘qish'));
  });

  test('add: sanasi bor vazifada takror kunlari tozalanadi', () async {
    final (_, prefs) = await mockPrefs();
    final n = await makeTimeline(prefs);
    await n.add(section: 'asr', title: 'Bir martalik', date: '2030-01-05', days: [1, 2], mdays: [3]);
    final it = byTitle(n, 'Bir martalik');
    expect(it.date, '2030-01-05');
    expect(it.days, isEmpty);
    expect(it.mdays, isEmpty);
  });

  test('add: bo‘lim ichida vaqt bo‘yicha tartiblanadi, vaqtsizlar oxirida', () async {
    final (_, prefs) = await mockPrefs();
    final n = await makeTimeline(prefs);
    await n.add(section: 'before_fajr', title: 'Vaqtsiz');
    await n.add(section: 'before_fajr', title: 'Kech', time: '05:30');
    await n.add(section: 'before_fajr', title: 'Erta', time: '04:10');

    final titles = [for (final e in n.debugState) if (e.section == 'before_fajr') e.title];
    expect(titles, ['Erta', 'Kech', 'Vaqtsiz']);
  });

  test('add: bo‘limlar kundagi tartibda: Bomdoddan avval → Bomdod → ... ', () async {
    final (_, prefs) = await mockPrefs();
    final n = await makeTimeline(prefs);
    await n.add(section: 'isha', title: 'Kechki');
    await n.add(section: 'before_fajr', title: 'Tong');
    final order = [for (final e in n.debugState) e.section];
    final idx = [for (final s in kPrayerSections) order.indexOf(s.$1)].where((i) => i >= 0).toList();
    expect(idx, orderedEquals([...idx]..sort()));
    expect(byTitle(n, 'Tong').section, 'before_fajr');
  });

  test('toggle: bajarildi belgisi almashadi', () async {
    final (_, prefs) = await mockPrefs();
    final n = await makeTimeline(prefs);
    await n.add(section: 'fajr', title: 'Zikr');
    final id = byTitle(n, 'Zikr').id;

    await n.toggle(id);
    expect(byTitle(n, 'Zikr').done, isTrue);
    await n.toggle(id);
    expect(byTitle(n, 'Zikr').done, isFalse);
  });

  test('remove: oddiy vazifa o‘chadi, qolganlariga tegmaydi', () async {
    final (_, prefs) = await mockPrefs();
    final n = await makeTimeline(prefs);
    await n.add(section: 'asr', title: 'A');
    await n.add(section: 'asr', title: 'B');
    await n.remove(byTitle(n, 'A').id);
    expect(n.debugState.any((e) => e.title == 'A'), isFalse);
    expect(n.debugState.any((e) => e.title == 'B'), isTrue);
    expect(n.debugState.where((e) => e.isPrayer), hasLength(5));
  });

  test('o‘zgarishlar saqlanadi: yangi notifier shu holatni tiklaydi', () async {
    final (_, prefs) = await mockPrefs();
    final first = await makeTimeline(prefs);
    await first.add(section: 'maghrib', title: 'Saqlanadigan');
    await first.toggle(byTitle(first, 'Saqlanadigan').id);

    final second = await makeTimeline(prefs);
    final it = byTitle(second, 'Saqlanadigan');
    expect(it.section, 'maghrib');
    expect(it.done, isTrue);
  });

  test('yangi kunda: belgilar tozalanadi, o‘tgan bajarilgan bir martaliklar olib tashlanadi', () async {
    final yesterdayDone = {'id': 'c_1', 'sec': 'fajr', 't': 'Eski', 'u': '', 'pr': 0, 'x': 1, 'dt': '2000-01-01'};
    final recurringDone = {'id': 'c_2', 'sec': 'fajr', 't': 'Har kuni', 'u': '', 'pr': 0, 'x': 1};
    final (_, prefs) = await mockPrefs({
      'home-timeline': jsonEncode([yesterdayDone, recurringDone]),
      'home-timeline-day': '2000-01-01',
    });
    final n = await makeTimeline(prefs);

    expect(n.debugState.any((e) => e.title == 'Eski'), isFalse);
    expect(byTitle(n, 'Har kuni').done, isFalse);
  });

  test('o‘tgan, lekin bajarilmagan bir martalik vazifa yangi kunda saqlanib qoladi', () async {
    final missed = {'id': 'c_3', 'sec': 'asr', 't': 'Unutilgan', 'u': '', 'pr': 0, 'x': 0, 'dt': '2000-01-01'};
    final (_, prefs) = await mockPrefs({
      'home-timeline': jsonEncode([missed]),
      'home-timeline-day': '2000-01-01',
    });
    final n = await makeTimeline(prefs);
    final it = byTitle(n, 'Unutilgan');
    expect(it.isPastOnce(DateTime.now()), isTrue);
    expect(it.done, isFalse);
  });

  test('buzilgan saqlangan JSON ilovani yiqitmaydi: standart namozlar tiklanadi', () async {
    final (_, prefs) = await mockPrefs({'home-timeline': '{bu json emas', 'home-timeline-day': '2000-01-01'});
    final n = await makeTimeline(prefs);
    expect(n.debugState.where((e) => e.isPrayer), hasLength(5));
  });

  group('"Bugun" va "Keyingi" ajratish qoidalari (TasksScreen shunga tayanadi)', () {
    final now = DateTime(2026, 12, 17); // payshanba
    const base = TimelineItem(id: 'x', section: 'fajr', title: 't');

    bool today(TimelineItem e) => e.runsOn(now) || (e.isPastOnce(now) && !e.done);

    test('har kuni takrorlanadigan vazifa bugunga kiradi', () {
      expect(today(base), isTrue);
    });

    test('ertangi bir martalik vazifa "Keyingi"da', () {
      final it = TimelineItem(id: 'x', section: 'fajr', title: 't', date: TimelineItem.isoDay(DateTime(2026, 12, 18)));
      expect(today(it), isFalse);
      expect(it.isPastOnce(now), isFalse);
    });

    test('kecha bajarilmagan qolgan vazifa bugunda ko‘rinadi, bajarilgani ko‘rinmaydi', () {
      const date = '2026-12-16';
      expect(today(const TimelineItem(id: 'a', section: 'fajr', title: 't', date: date)), isTrue);
      expect(today(const TimelineItem(id: 'b', section: 'fajr', title: 't', date: date, done: true)), isFalse);
    });
  });
}
