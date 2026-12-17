import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/features/focus/focus_store.dart';

import 'helpers/test_env.dart';

/// Titroq (haptic) sinovda kanalga murojaat qilmasligi uchun o'chirilgan.
const _noVibe = {'tracker-prefs': '{"vibe":false}'};

int _now() => DateTime.now().millisecondsSinceEpoch;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<FocusStore> make({Map<String, dynamic>? nd, Map<String, dynamic>? shop, Map<String, Object> extra = const {}}) async {
    final (_, prefs) = await mockPrefs({
      ..._noVibe,
      if (nd != null) 'nd-v1': jsonEncode(nd),
      if (shop != null) 'nd-shop': jsonEncode(shop),
      ...extra,
    });
    return FocusStore(prefs);
  }

  Map<String, dynamic> run(FocusStore f) => (f.d['run'] as Map).cast<String, dynamic>();

  group('taymer', () {
    testWidgets('start: seans boshlanadi, stop: tozalanadi', (tester) async {
      final f = await make();
      expect(f.run, isNull);
      f.start(25);
      expect(f.run, isNotNull);
      expect(f.isBreak, isFalse);
      expect(f.isStopwatch, isFalse);
      expect(run(f)['tot'], 1500);
      expect(f.left, inInclusiveRange(1497, 1500));
      f.stop();
      expect(f.run, isNull);
      f.dispose();
    });

    testWidgets('pauza: qolgan vaqt saqlanadi, davom ettirilganda yangi tugash vaqti hisoblanadi', (tester) async {
      final f = await make();
      f.start(25);
      final end = run(f)['end'] as int;
      f.togglePause(at: end - 600000);
      expect(f.paused, isTrue);
      expect(run(f)['p'], 600);

      final resumeAt = end + 123000;
      f.togglePause(at: resumeAt);
      expect(f.paused, isFalse);
      expect(run(f)['end'], resumeAt + 600000);
      f.dispose();
    });

    testWidgets('addFive: vaqt, jami va daqiqa 5 ga oshadi; tanaffusda daqiqa o‘zgarmaydi', (tester) async {
      final f = await make();
      f.start(25);
      final end = run(f)['end'] as int;
      f.addFive();
      expect(run(f)['end'], end + 300000);
      expect(run(f)['tot'], 1800);
      expect(run(f)['m'], 30);
      f.stop();

      f.start(5, brk: true);
      f.addFive();
      expect(run(f)['tot'], 600);
      expect(run(f)['m'], 5);
      f.dispose();
    });

    testWidgets('o‘rtada to‘xtatilsa bekor qilingan seans yoziladi; darhol to‘xtatilsa yozilmaydi', (tester) async {
      final f = await make();
      f.start(25);
      final end = run(f)['end'] as int;
      f.stop(at: end - 1200000); // 300 soniya bajarilgan
      expect(f.cancels, hasLength(1));
      expect(f.cancels.first['m'], 25);
      expect(f.cancels.first['e'], 5);
      expect(f.run, isNull);

      f.start(25);
      f.stop();
      expect(f.cancels, hasLength(1), reason: 'birinchi soniyalarda jarima yo‘q');
      f.dispose();
    });

    testWidgets('vaqt tugaganda seans yoziladi va done hodisasi beriladi', (tester) async {
      final f = await make(nd: {
        'run': {'end': _now() - 2000, 'tot': 1500, 'm': 25, 'brk': 0, 'p': null, 'k': null, 'sp': 2},
      });
      expect(f.run, isNotNull);
      await tester.pump(const Duration(seconds: 1));

      expect(f.run, isNull);
      expect(f.sessions, hasLength(1));
      expect(f.sessions.first['m'], 25);
      expect(f.sessions.first['s'], 2);
      expect(f.takeEvent(), FocusEvent.done);
      expect(f.takeEvent(), isNull);
      expect(f.totalMinutes, 25);
      f.dispose();
    });

    testWidgets('tanaffus tugaganda seans yozilmaydi', (tester) async {
      final f = await make(nd: {
        'run': {'end': _now() - 2000, 'tot': 300, 'm': 5, 'brk': 1, 'p': null, 'k': null, 'sp': null},
      });
      await tester.pump(const Duration(seconds: 1));
      expect(f.run, isNull);
      expect(f.sessions, isEmpty);
      expect(f.takeEvent(), FocusEvent.breakDone);
      f.dispose();
    });

    testWidgets('pauzadagi taymer o‘z-o‘zidan tugamaydi', (tester) async {
      final f = await make(nd: {
        'run': {'end': _now() - 2000, 'tot': 1500, 'm': 25, 'brk': 0, 'p': 300, 'k': null, 'sp': 0},
      });
      await tester.pump(const Duration(seconds: 3));
      expect(f.run, isNotNull);
      expect(f.sessions, isEmpty);
      f.stop();
      f.dispose();
    });
  });

  group('sekundomer', () {
    testWidgets('1 daqiqadan qisqa seans saqlanmaydi (swShort)', (tester) async {
      final f = await make();
      f.startStopwatch();
      (f.d['run'] as Map)['st'] = _now() - 30000;
      expect(f.finishStopwatch(), isFalse);
      expect(f.sessions, isEmpty);
      expect(f.run, isNull);
      expect(f.takeEvent(), FocusEvent.swShort);
      f.dispose();
    });

    testWidgets('2 daqiqalik seans daraxt bo‘lib saqlanadi (swDone)', (tester) async {
      final f = await make();
      f.startStopwatch(note: '  Kitob  ');
      (f.d['run'] as Map)['st'] = _now() - 125000;
      expect(f.finishStopwatch(), isTrue);
      expect(f.sessions, hasLength(1));
      expect(f.sessions.first['m'], 2);
      expect(f.sessions.first['sw'], 1);
      expect(f.sessions.first['nt'], 'Kitob');
      expect(f.takeEvent(), FocusEvent.swDone);
      f.dispose();
    });

    testWidgets('bosqich har 5 daqiqada almashadi va 10 dan oshmaydi', (tester) async {
      final f = await make();
      f.startStopwatch();
      (f.d['run'] as Map)['st'] = _now() - 12 * 60000;
      expect(f.stage, 3);
      (f.d['run'] as Map)['st'] = _now() - 600 * 60000;
      expect(f.stage, 10);
      f.stop();
      f.dispose();
    });

    testWidgets('finishStopwatch oddiy taymerda hech narsa qilmaydi', (tester) async {
      final f = await make();
      f.start(25);
      expect(f.finishStopwatch(), isFalse);
      expect(f.run, isNotNull);
      f.stop();
      f.dispose();
    });
  });

  group('vazifalar', () {
    testWidgets('qo‘shish, nomini o‘zgartirish, tanlash', (tester) async {
      final f = await make();
      final id = f.addTask('Kitob');
      expect(f.tasks.single['n'], 'Kitob');
      f.renameTask(id, 'Kitob o‘qish');
      expect(f.task(id)!['n'], 'Kitob o‘qish');
      f.select(id);
      expect(f.selected, id);
      f.dispose();
    });

    testWidgets('o‘chirilganda tanlov tozalanadi, eski seanslarda nom saqlanib qoladi', (tester) async {
      final f = await make(nd: {
        'tasks': [
          {'id': 'a', 'n': 'Kitob'},
        ],
        'sel': 'a',
        'ses': [
          {'t': _now(), 'm': 25, 'k': 'a', 's': 0},
        ],
      });
      f.deleteTask('a');
      expect(f.tasks, isEmpty);
      expect(f.selected, isNull);
      expect(f.sessions, hasLength(1));
      expect(f.sessions.first['kn'], 'Kitob');
      f.dispose();
    });
  });

  group('yulduzlar va do‘kon', () {
    testWidgets('balans = fokus daqiqalari + bonus - sarflangan; manfiy bo‘lmaydi', (tester) async {
      final f = await make(
        nd: {'ses': [{'t': _now(), 'm': 100, 's': 0}]},
        shop: {'bonus': 20, 'spent': 50},
      );
      expect(f.balance, 70);
      f.dispose();

      final g = await make(
        nd: {'ses': [{'t': _now(), 'm': 10, 's': 0}]},
        shop: {'spent': 500},
      );
      expect(g.balance, 0);
      g.dispose();
    });

    testWidgets('buy: yetarli yulduz bo‘lsa sotib oladi, takror va qimmatini rad etadi', (tester) async {
      final f = await make(nd: {'ses': [{'t': _now(), 'm': 100, 's': 0}]});
      expect(f.owns('c:h2'), isFalse);
      expect(f.buy('c:h2', 60), isTrue);
      expect(f.owns('c:h2'), isTrue);
      expect(f.balance, 40);
      expect(f.buy('c:h2', 10), isFalse); // allaqachon bor
      expect(f.buy('c:h3', 100), isFalse); // yulduz yetmaydi
      expect(f.owns('c:h3'), isFalse);
      expect(f.balance, 40);
      f.dispose();
    });

    testWidgets('sotib olingan narsa prefsga yoziladi va qayta ochilganda saqlanadi', (tester) async {
      final (_, prefs) = await mockPrefs({
        ..._noVibe,
        'nd-v1': jsonEncode({'ses': [{'t': _now(), 'm': 100, 's': 0}]}),
      });
      final f = FocusStore(prefs);
      expect(f.buy('c:h2', 60), isTrue);
      f.dispose();

      final again = FocusStore(prefs);
      expect(again.owns('c:h2'), isTrue);
      expect(again.balance, 40);
      again.dispose();
    });

    testWidgets('boshlang‘ich narsalar bepul; soat bo‘yicha ochiladigan personaj faqat yetarli vaqtda', (tester) async {
      final f = await make();
      expect(f.owns('c:h1'), isTrue);
      expect(f.owns('i:0'), isTrue);
      expect(f.owns('c:h28'), isFalse);
      f.dispose();

      final g = await make(nd: {'ses': [{'t': _now(), 'm': 600, 's': 0}]}); // 10 soat
      expect(g.owns('c:h28'), isTrue);
      expect(g.owns('c:h29'), isFalse); // 50 soat kerak
      g.dispose();
    });

    testWidgets('setCharacter va setIsland faqat egalik qilingan narsani qabul qiladi', (tester) async {
      final f = await make();
      f.setCharacter('h5');
      expect(f.character, 'h1');
      f.setIsland(3);
      expect(f.island, 0);

      f.setCharacter('h1');
      expect(f.character, 'h1');
      f.dispose();
    });

    testWidgets('noto‘g‘ri personaj kodi h1 ga qaytariladi', (tester) async {
      final f = await make(extra: {'nd-char': 'zzz'});
      expect(f.character, 'h1');
      f.dispose();
    });

    testWidgets('seans davomida daraxt va orol o‘zgartirilmaydi', (tester) async {
      final f = await make();
      f.setTree(2);
      expect(f.d['ts'], 2);
      f.start(25);
      f.setTree(4);
      expect(f.d['ts'], 2);
      f.stop();
      f.dispose();
    });
  });
}
