import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lib/ ichida print() va debugPrint() yo‘q', () {
    final pat = RegExp(r'\b(print|debugPrint)\s*\(');
    final bad = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      for (final m in pat.allMatches(src)) {
        final line = '\n'.allMatches(src.substring(0, m.start)).length + 1;
        bad.add('${f.path}:$line');
      }
    }
    expect(bad, isEmpty, reason: 'print/debugPrint topildi:\n${bad.join('\n')}');
  });
}
