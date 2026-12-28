import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/features/home/home_screen.dart';
import 'package:madeena_app/features/timeline_editor/task_sheet.dart';

import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TimelineItem.runsOn', () {
    final thu = DateTime(2026, 12, 17); // payshanba, weekday == 4
    final fri = DateTime(2026, 12, 18);

    test('takrorsiz va sanasiz vazifa har kuni ishlaydi', () {
      const it = TimelineItem(id: 'a', section: 'fajr', title: 't');
      expect(it.runsOn(thu), isTrue);
      expect(it.runsOn(fri), isTrue);
    });

    test('namoz har doim ishlaydi', () {
      const it = TimelineItem(id: 'p', section: 'fajr', title: 'Bomdod', isPrayer: true, days: [1]);
      expect(it.runsOn(thu), isTrue);
    });

    test('bir martalik vazifa faqat o‘z sanasida', () {
      const it = TimelineItem(id: 'a', section: 'fajr', title: 't', date: '2026-12-17');
      expect(it.runsOn(thu), isTrue);
      expect(it.runsOn(fri), isFalse);
    });

    test('hafta kunlari bo‘yicha (1 = dushanba ... 7 = yakshanba)', () {
      const it = TimelineItem(id: 'a', section: 'fajr', title: 't', days: [4, 7]);
      expect(it.runsOn(thu), isTrue);
      expect(it.runsOn(fri), isFalse);
      expect(it.runsOn(DateTime(2026, 12, 20)), isTrue); // yakshanba
    });

    test('oy kunlari bo‘yicha', () {
      const it = TimelineItem(id: 'a', section: 'fajr', title: 't', mdays: [17, 31]);
      expect(it.runsOn(thu), isTrue);
      expect(it.runsOn(fri), isFalse);
      expect(it.runsOn(DateTime(2026, 12, 31)), isTrue);
    });

    test('hijriy oy kunlari bo‘yicha: Rajab 1448 ning 1-kuni 10-dekabr 2026', () {
      const it = TimelineItem(id: 'a', section: 'fajr', title: 't', hmdays: [1]);
      expect(it.runsOn(DateTime(2026, 12, 10)), isTrue);
      expect(it.runsOn(DateTime(2026, 12, 11)), isFalse);
    });
  });

  group('TimelineItem.endTime va isPastOnce', () {
    test('boshlanish + davomiylik', () {
      const it = TimelineItem(id: 'a', section: 'fajr', title: 't', subtitle: '09:00', dur: 45);
      expect(it.endTime, '09:45');
    });

    test('yarim tundan o‘tib ketsa 24 soatga o‘raladi', () {
      const it = TimelineItem(id: 'a', section: 'fajr', title: 't', subtitle: '23:30', dur: 45);
      expect(it.endTime, '00:15');
    });

    test('davomiylik yoki vaqt yo‘q bo‘lsa bo‘sh', () {
      expect(const TimelineItem(id: 'a', section: 'fajr', title: 't', subtitle: '09:00').endTime, '');
      expect(const TimelineItem(id: 'a', section: 'fajr', title: 't', subtitle: 'ertalab', dur: 30).endTime, '');
    });

    test('isPastOnce faqat sanasi o‘tgan bir martalikda true', () {
      final now = DateTime(2026, 12, 17);
      expect(const TimelineItem(id: 'a', section: 'fajr', title: 't', date: '2026-12-16').isPastOnce(now), isTrue);
      expect(const TimelineItem(id: 'a', section: 'fajr', title: 't', date: '2026-12-17').isPastOnce(now), isFalse);
      expect(const TimelineItem(id: 'a', section: 'fajr', title: 't').isPastOnce(now), isFalse);
    });

    test('isoDay nollar bilan to‘ldiradi', () {
      expect(TimelineItem.isoDay(DateTime(2026, 3, 7)), '2026-03-07');
    });
  });

  group('TimelineItem JSON', () {
    test('aylanish: barcha maydonlar saqlanadi', () {
      const it = TimelineItem(
        id: 'c_1',
        section: 'asr',
        title: 'Sport',
        subtitle: '17:00',
        done: true,
        days: [1, 3],
        mdays: [5],
        hmdays: [10],
        dur: 60,
        rem: 15,
      );
      final back = TimelineItem.fromJson(it.toJson());
      expect(back.toJson(), it.toJson());
      expect(back.done, isTrue);
      expect(back.days, [1, 3]);
      expect(back.rem, 15);
    });

    test('toJson bo‘sh/standart maydonlarni yozmaydi', () {
      final j = const TimelineItem(id: 'a', section: 'fajr', title: 't').toJson();
      expect(j.containsKey('d'), isFalse);
      expect(j.containsKey('dur'), isFalse);
      expect(j.containsKey('rem'), isFalse);
      expect(j.containsKey('dt'), isFalse);
    });

    test('fromJson chegaradan tashqari kunlarni tashlab yuboradi va standartlarni qo‘yadi', () {
      final it = TimelineItem.fromJson({
        'id': 'a',
        'd': [0, 1, 7, 8],
        'md': [0, 15, 32],
        'hmd': [1, 31],
      });
      expect(it.days, [1, 7]);
      expect(it.mdays, [15]);
      expect(it.hmdays, [1]);
      expect(it.section, 'before_fajr');
      expect(it.rem, -1);
      expect(it.dur, 0);
    });
  });

  group('task_sheet yordamchilari', () {
    test('durLabel', () {
      expect(durLabel(0), 'Yo’q');
      expect(durLabel(45), '45 daq');
      expect(durLabel(60), '1 soat');
      expect(durLabel(90), '1 s 30 daq');
      expect(durLabel(120), '2 soat');
    });

    test('remLabel', () {
      expect(remLabel(-1), 'Yo’q');
      expect(remLabel(0), 'Vaqtida');
      expect(remLabel(15), '15 daq oldin');
    });

    test('taskMeta: vaqt–tugash · takror · eslatma', () {
      const it = TimelineItem(id: 'a', section: 'fajr', title: 't', subtitle: '09:00', dur: 30, rem: 10);
      expect(taskMeta(it), '09:00–09:30 · Har kuni · 🔔 10 daq oldin');
    });

    test('taskMeta: bir martalik vazifa sanasi', () {
      const it = TimelineItem(id: 'a', section: 'fajr', title: 't', date: '2026-12-17');
      expect(taskMeta(it), '17 dekabr');
    });

    test('taskMeta: hafta, oy va hijriy kunlar', () {
      expect(taskMeta(const TimelineItem(id: 'a', section: 'f', title: 't', days: [1, 3])), 'Du Ch');
      expect(taskMeta(const TimelineItem(id: 'a', section: 'f', title: 't', mdays: [1, 15])), 'Milodiy: 1, 15');
      expect(taskMeta(const TimelineItem(id: 'a', section: 'f', title: 't', hmdays: [1])), 'Hijriy: 1');
    });

    test('taskMeta: vaqtsiz vazifada faqat davomiylik, eslatma ko‘rsatilmaydi', () {
      const it = TimelineItem(id: 'a', section: 'fajr', title: 't', dur: 90, rem: 5);
      expect(taskMeta(it), '1 s 30 daq · Har kuni');
    });

    test('taskMeta: namozda "Har kuni" yozilmaydi', () {
      const it = TimelineItem(id: 'p', section: 'fajr', title: 'Bomdod', subtitle: '05:30', isPrayer: true);
      expect(taskMeta(it), '05:30');
    });
  });

  group('HomeTimelineNotifier: edit va move (tahrirlash ekrani)', () {
    TimelineItem byTitle(HomeTimelineNotifier n, String t) => n.debugState.firstWhere((e) => e.title == t);

    test('edit: nom, bo‘lim va vaqt o‘zgaradi, bajarilgan belgisi saqlanadi', () async {
      final (_, prefs) = await mockPrefs();
      final n = await makeTimeline(prefs);
      await n.add(section: 'fajr', title: 'Eski nom', time: '06:00');
      final id = byTitle(n, 'Eski nom').id;
      await n.toggle(id);

      await n.edit(id, section: 'asr', title: 'Yangi nom', time: '16:00', dur: 30);
      final it = byTitle(n, 'Yangi nom');
      expect(it.id, id);
      expect(it.section, 'asr');
      expect(it.subtitle, '16:00');
      expect(it.dur, 30);
      expect(it.done, isTrue);
      expect(n.debugState.any((e) => e.title == 'Eski nom'), isFalse);
    });

    test('edit: namozni o‘zgartirib bo‘lmaydi', () async {
      final (_, prefs) = await mockPrefs();
      final n = await makeTimeline(prefs);
      final before = n.debugState.firstWhere((e) => e.id == 'p_fajr');
      await n.edit('p_fajr', section: 'isha', title: 'Buzildi');
      final after = n.debugState.firstWhere((e) => e.id == 'p_fajr');
      expect(after.title, before.title);
      expect(after.section, before.section);
    });

    test('move: vaqtsiz qo‘shni vazifalar o‘rin almashadi', () async {
      final (_, prefs) = await mockPrefs();
      final n = await makeTimeline(prefs);
      await n.add(section: 'before_fajr', title: 'A');
      await n.add(section: 'before_fajr', title: 'B');
      final a = byTitle(n, 'A').id;
      final b = byTitle(n, 'B').id;

      expect(n.canMove(a, -1), isFalse); // eng yuqorida
      expect(n.canMove(b, -1), isTrue);
      await n.move(b, -1);
      final order = [for (final e in n.debugState) if (e.section == 'before_fajr') e.title];
      expect(order, ['B', 'A']);
    });

    test('move: vaqti har xil vazifalar o‘rin almashmaydi', () async {
      final (_, prefs) = await mockPrefs();
      final n = await makeTimeline(prefs);
      await n.add(section: 'before_fajr', title: 'A', time: '04:00');
      await n.add(section: 'before_fajr', title: 'B', time: '05:00');
      expect(n.canMove(byTitle(n, 'B').id, -1), isFalse);
      await n.move(byTitle(n, 'B').id, -1);
      final order = [for (final e in n.debugState) if (e.section == 'before_fajr') e.title];
      expect(order, ['A', 'B']);
    });

    test('move: namozni siljitib bo‘lmaydi', () async {
      final (_, prefs) = await mockPrefs();
      final n = await makeTimeline(prefs);
      expect(n.canMove('p_fajr', 1), isFalse);
      expect(n.canMove('yo‘q-id', 1), isFalse);
    });
  });

  test('kPrayerSections: 7 ta bo‘lim, kun tartibida', () {
    expect([for (final s in kPrayerSections) s.$1],
        ['before_fajr', 'fajr', 'dhuhr', 'asr', 'maghrib', 'isha', 'after_isha']);
  });
}
