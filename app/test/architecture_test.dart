import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Fayllar yana ulkan bo'lib ketmasligi uchun chegara.
void main() {
  test('lib/ dagi hech bir Dart fayl 1000 qatordan oshmaydi', () {
    final big = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final n = f.readAsLinesSync().length;
      if (n > 1000) big.add('${f.path}: $n qator');
    }
    expect(big, isEmpty, reason: big.join('\n'));
  });

  test('part of fayllar import e\'lon qilmaydi', () {
    final bad = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final s = f.readAsStringSync();
      if (RegExp(r"^part of ", multiLine: true).hasMatch(s) &&
          RegExp(r"^import ", multiLine: true).hasMatch(s)) {
        bad.add(f.path);
      }
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });
}
