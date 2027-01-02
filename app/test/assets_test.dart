import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/features/focus/focus_data.dart';

/// Kodda ko'rsatilgan rasm yo'li yo'q yoki buzuq (0 bayt / noto'g'ri sarlavha)
/// bo'lsa, ilova ochilganda emas, test paytida darhol ushlanadi.
void main() {
  bool hasValidHeader(String path, List<int> bytes) {
    final lower = path.toLowerCase();
    if (bytes.length < 12) return false;
    if (lower.endsWith('.webp')) {
      return bytes[0] == 0x52 && // R
          bytes[1] == 0x49 && // I
          bytes[2] == 0x46 && // F
          bytes[3] == 0x46 && // F
          bytes[8] == 0x57 && // W
          bytes[9] == 0x45 && // E
          bytes[10] == 0x42 && // B
          bytes[11] == 0x50; // P
    }
    if (lower.endsWith('.png')) {
      const sig = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
      for (var i = 0; i < sig.length; i++) {
        if (bytes[i] != sig[i]) return false;
      }
      return true;
    }
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
      return bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
    }
    return true;
  }

  List<String> invalid(Iterable<String> paths) {
    final out = <String>[];
    for (final p in paths) {
      final f = File(p);
      if (!f.existsSync()) {
        out.add('$p (missing)');
        continue;
      }
      final bytes = f.readAsBytesSync();
      if (bytes.isEmpty) {
        out.add('$p (0 bytes)');
        continue;
      }
      if (!hasValidHeader(p, bytes)) {
        out.add('$p (bad header)');
      }
    }
    return out;
  }

  test('barcha orol rasmlari va kichik nusxalari mavjud va yaroqli', () {
    expect(invalid([for (final i in kFocusIslands) ...[i.image, i.thumb]]), isEmpty);
  });

  test('har bir daraxt turi uchun 1–10 bosqich rasmlari mavjud va yaroqli', () {
    final paths = [
      for (var sp = 0; sp < kTreeIds.length; sp++)
        for (var st = 1; st <= 10; st++) treeAsset(sp, st),
    ];
    expect(invalid(paths), isEmpty);
  });

  test('dekor rasmlari mavjud va yaroqli', () {
    expect(invalid([for (final d in kDecor) 'assets/img/decor/${d.id}.webp']), isEmpty);
  });

  test('nishon (badge) rasmlari mavjud va yaroqli', () {
    expect(invalid([for (var i = 1; i <= kFocusBadges.length; i++) 'assets/img/badges/h$i.webp']), isEmpty);
  });

  test('personajlar va ularning 9 ta pozasi mavjud va yaroqli', () {
    final paths = [
      for (var c = 1; c <= 31; c++) ...[
        charAsset('h$c'),
        for (var p = 1; p <= 9; p++) poseAsset('h$c', p),
      ],
    ];
    expect(invalid(paths), isEmpty);
  });

  test('kodda to‘g‘ridan-to‘g‘ri yozilgan asosiy rasmlar mavjud va yaroqli', () {
    expect(
      invalid(const [
        'assets/img/garden/island.webp',
        'assets/img/splash_light.webp',
        'assets/img/splash_dark.webp',
        'assets/img/nav_bog.webp',
        'assets/img/qalb-happy.png',
        'assets/img/embedded-a0c6a4bf15ad.png',
      ]),
      isEmpty,
    );
  });
}
