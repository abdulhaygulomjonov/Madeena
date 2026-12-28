import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Regressiyadan himoya: `catch (_) {}` ko'rinishidagi jim yutilgan xatolar
/// qaytib kelmasligi kerak. Xatoni kamida `AppLog.error` ga yozing.
void main() {
  test('lib/ ichida bo‘sh catch bloki yo‘q', () {
    final empty = RegExp(r'catch\s*\(\s*\w+(\s*,\s*\w+)?\s*\)\s*\{\s*\}');
    final bad = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      for (final m in empty.allMatches(src)) {
        final line = '\n'.allMatches(src.substring(0, m.start)).length + 1;
        bad.add('${f.path}:$line');
      }
    }
    expect(bad, isEmpty, reason: 'Bo‘sh catch topildi:\n${bad.join('\n')}');
  });
}
