import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/features/focus/focus_data.dart';

void main() {
  group('katalog yaxlitligi', () {
    test('orol id lari noyob, birinchisi bepul, narxlar o‘smaydigan emas', () {
      final ids = kFocusIslands.map((e) => e.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      expect(kFocusIslands.first.price, 0);
      for (var i = 1; i < kFocusIslands.length; i++) {
        expect(kFocusIslands[i].price, greaterThanOrEqualTo(kFocusIslands[i - 1].price), reason: kFocusIslands[i].id);
        expect(kFocusIslands[i].price, greaterThan(0), reason: kFocusIslands[i].id);
      }
    });

    test('personaj joylashuvi (x, y, w) foiz oralig‘ida', () {
      for (final i in kFocusIslands) {
        for (final v in [i.x, i.y, i.w]) {
          expect(v, inInclusiveRange(1, 99), reason: i.id);
        }
      }
    });

    test('kiyimlar va narxlari soni teng, do‘kondagilari pullik', () {
      expect(kCostumes.length, kCostumePrices.length);
      expect(kShopCostumes, lessThanOrEqualTo(kCostumes.length));
      expect(kCostumePrices.first, 0);
      for (var i = 1; i < kShopCostumes; i++) {
        expect(kCostumePrices[i], greaterThan(0), reason: kCostumes[i]);
      }
      // Do'konda sotilmaydigan (mukofot) kiyimlar bepul.
      for (var i = kShopCostumes; i < kCostumePrices.length; i++) {
        expect(kCostumePrices[i], 0, reason: kCostumes[i]);
      }
      expect(kCostumes.toSet(), hasLength(kCostumes.length));
    });

    test('daraxt nomlari va id lari bir xil sonda, id lar noyob', () {
      expect(kTreeNames.length, kTreeIds.length);
      expect(kTreeIds.toSet(), hasLength(kTreeIds.length));
    });

    test('dekor: id noyob, narxi musbat, pro lari bor', () {
      expect(kDecor.map((d) => d.id).toSet(), hasLength(kDecor.length));
      expect(kDecor.every((d) => d.price > 0), isTrue);
      expect(kDecor.where((d) => d.pro), isNotEmpty);
    });

    test('nishonlar: nomlar noyob, maqsadlar musbat', () {
      expect(kFocusBadges.map((b) => b.name).toSet(), hasLength(kFocusBadges.length));
      expect(kFocusBadges.every((b) => b.goal > 0), isTrue);
    });

    test('rang temalari id lari noyob', () {
      expect(kColorThemes.map((t) => t.$1).toSet(), hasLength(kColorThemes.length));
    });

    test('mukofot soatlari: kalitlar personaj id laridek, qiymatlar musbat', () {
      expect(kEarnHours.keys.every((k) => RegExp(r'^h\d+$').hasMatch(k)), isTrue);
      expect(kEarnHours.values.every((v) => v > 0), isTrue);
    });
  });

  group('yo‘l yasovchilar', () {
    test('rasm yo‘llari', () {
      expect(treeAsset(2, 3), 'assets/img/trees/anor-3.webp');
      expect(charAsset('h5'), 'assets/img/chars/h5.webp');
      expect(poseAsset('h5', 2), 'assets/img/poses/h5-2.webp');
      expect(kFocusIslands.first.image, 'assets/img/islands/gulzor.webp');
      expect(kFocusIslands.first.thumb, 'assets/img/islands/gulzor-s.webp');
    });
  });

  group('vaqt formatlari', () {
    test('fmtMinutes', () {
      expect(fmtMinutes(0), '0 daq');
      expect(fmtMinutes(45), '45 daq');
      expect(fmtMinutes(60), '1 s');
      expect(fmtMinutes(90), '1 s 30 daq');
      expect(fmtMinutes(125), '2 s 5 daq');
    });

    test('mmss', () {
      expect(mmss(0), '00:00');
      expect(mmss(75), '01:15');
      expect(mmss(3599), '59:59');
    });

    test('clock: soat bo‘lsa h:mm:ss, aks holda mm:ss', () {
      expect(clock(59), '00:59');
      expect(clock(3599), '59:59');
      expect(clock(3600), '1:00:00');
      expect(clock(3725), '1:02:05');
    });
  });
}
