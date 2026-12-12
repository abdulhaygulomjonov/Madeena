import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/features/focus/focus_data.dart';

/// Kodda ko'rsatilgan rasm yo'li yo'q faylga ishora qilsa, ilova ishga tushganda
/// emas, ayni shu ekran ochilganda xato beradi. Shuni oldindan ushlaymiz.
void main() {
  List<String> missing(Iterable<String> paths) => [for (final p in paths) if (!File(p).existsSync()) p];

  test('barcha orol rasmlari va kichik nusxalari mavjud', () {
    expect(missing([for (final i in kFocusIslands) ...[i.image, i.thumb]]), isEmpty);
  });

  test('har bir daraxt turi uchun 1–10 bosqich rasmlari mavjud', () {
    final paths = [
      for (var sp = 0; sp < kTreeIds.length; sp++)
        for (var st = 1; st <= 10; st++) treeAsset(sp, st),
    ];
    expect(missing(paths), isEmpty);
  });

  test('dekor rasmlari mavjud', () {
    expect(missing([for (final d in kDecor) 'assets/img/decor/${d.id}.webp']), isEmpty);
  });

  test('nishon (badge) rasmlari mavjud', () {
    expect(missing([for (var i = 1; i <= kFocusBadges.length; i++) 'assets/img/badges/h$i.webp']), isEmpty);
  });

  test('personajlar va ularning 9 ta pozasi mavjud', () {
    final paths = [
      for (var c = 1; c <= 31; c++) ...[
        charAsset('h$c'),
        for (var p = 1; p <= 9; p++) poseAsset('h$c', p),
      ],
    ];
    expect(missing(paths), isEmpty);
  });

  test('kodda to‘g‘ridan-to‘g‘ri yozilgan asosiy rasmlar mavjud', () {
    expect(
      missing(const [
        'assets/img/garden/island.webp',
        'assets/img/splash_light.png',
        'assets/img/splash_dark.png',
        'assets/img/nav_bog.webp',
        'assets/img/qalb-happy.png',
        'assets/img/embedded-a0c6a4bf15ad.png',
      ]),
      isEmpty,
    );
  });
}
