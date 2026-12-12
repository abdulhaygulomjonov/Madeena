import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';
import 'package:madeena_app/features/notifications/memo_store.dart';

Future<MemoStore> _store([Map<String, Object> initial = const {}]) async {
  SharedPreferences.setMockInitialValues(initial);
  return MemoStore(PrefsStore(await SharedPreferences.getInstance()));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MemoStore', () {
    test('yangi eslatma (id = 0): id beriladi, matn tozalanadi, vaqtlar saralanadi', () async {
      final s = await _store();
      await s.upsert(const Memo(id: 0, text: '  Salom  ', times: ['10:00', '08:00']));
      final list = s.load();
      expect(list, hasLength(1));
      expect(list.single.id, greaterThan(0));
      expect(list.single.text, 'Salom');
      expect(list.single.times, ['08:00', '10:00']);
      expect(list.single.on, isTrue);
    });

    test('mavjud id bilan upsert yangisini qo‘shmaydi, almashtiradi', () async {
      final s = await _store();
      await s.upsert(const Memo(id: 7, text: 'a', times: ['09:00']));
      await s.upsert(const Memo(id: 7, text: 'b', times: ['09:30']));
      final list = s.load();
      expect(list, hasLength(1));
      expect(list.single.text, 'b');
      expect(list.single.times, ['09:30']);
    });

    test('remove faqat kerakli eslatmani o‘chiradi', () async {
      final s = await _store();
      await s.upsert(const Memo(id: 1, text: 'a', times: []));
      await s.upsert(const Memo(id: 2, text: 'b', times: []));
      await s.remove(1);
      expect(s.load().map((m) => m.id), [2]);
    });

    test('setOn faqat bitta eslatmani o‘zgartiradi', () async {
      final s = await _store();
      await s.upsert(const Memo(id: 3, text: 'a', times: []));
      await s.upsert(const Memo(id: 4, text: 'b', times: []));
      await s.setOn(3, false);
      final byId = {for (final m in s.load()) m.id: m};
      expect(byId[3]!.on, isFalse);
      expect(byId[4]!.on, isTrue);
    });

    test('buzilgan JSON bo‘lsa bo‘sh ro‘yxat qaytadi (yiqilmaydi)', () async {
      expect((await _store({'nd-memos': '{{not json'})).load(), isEmpty);
    });

    test('JSON ro‘yxat emas, obyekt bo‘lsa bo‘sh ro‘yxat', () async {
      expect((await _store({'nd-memos': '{"a":1}'})).load(), isEmpty);
    });

    test('ro‘yxatdagi yaroqsiz elementlar tashlab yuboriladi, yaroqlisi qoladi', () async {
      final s = await _store({
        'nd-memos': '[1, {"text":"idsiz"}, {"id":4,"text":"z","times":["7:30","xx"],"on":1}]',
      });
      final list = s.load();
      expect(list, hasLength(1));
      expect(list.single.id, 4);
      expect(list.single.times, ['07:30']);
    });
  });

  group('Memo.fromJson', () {
    test('Map bo‘lmasa yoki id bo‘lmasa null', () {
      expect(Memo.fromJson(null), isNull);
      expect(Memo.fromJson('x'), isNull);
      expect(Memo.fromJson({'text': 'a'}), isNull);
      expect(Memo.fromJson({'id': 'abc'}), isNull);
    });

    test('on: 1 / true → yoqilgan, 0 / yo‘q → o‘chiq', () {
      expect(Memo.fromJson({'id': 1, 'on': 1})!.on, isTrue);
      expect(Memo.fromJson({'id': 1, 'on': true})!.on, isTrue);
      expect(Memo.fromJson({'id': 1, 'on': 0})!.on, isFalse);
      expect(Memo.fromJson({'id': 1})!.on, isFalse);
    });

    test('matn yo‘q bo‘lsa bo‘sh satr, takroriy vaqtlar bitta bo‘ladi', () {
      final m = Memo.fromJson({'id': 2, 'times': ['08:00', '8:00']})!;
      expect(m.text, '');
      expect(m.times, ['08:00']);
    });
  });

  group('memoRange', () {
    test('bir kunda eng ko‘pi bilan kMemoMaxTimes ta vaqt', () {
      expect(memoRange(0, 100000, 1).length, kMemoMaxTimes);
    });

    test('qadam yarim soat', () {
      expect(memoRange(8 * 60, 9 * 60, 30), ['08:00', '08:30', '09:00']);
    });

    test('manfiy qadam bo‘sh ro‘yxat beradi', () {
      expect(memoRange(0, 100, -5), isEmpty);
    });
  });
}
