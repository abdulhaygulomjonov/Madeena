import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Map kalitlari faqat `K` konstantalaridan olinsin (`lib/core/models/keys.dart`).
void main() {
  test('lib/ da satr ko\'rinishidagi kalit bilan o\'qish yo\'q', () {
    final literal = RegExp(r"""[A-Za-z0-9_\)\]!?]\[\s*'[A-Za-z_][A-Za-z0-9_-]*'\s*\]""");
    final bad = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue; // izohlar kod emas
        if (literal.hasMatch(lines[i])) bad.add('${f.path}:${i + 1}');
      }
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });
}
