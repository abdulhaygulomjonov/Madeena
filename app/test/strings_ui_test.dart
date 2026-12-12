import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// UiStr faylining butunligini tekshiradi (takror/yo'q kalitlar).
void main() {
  final src = File('lib/app/l10n/strings_ui.dart').readAsStringSync();
  final decl = RegExp(r"static const String (\w+) = '((?:[^'\\]|\\.)*)';");
  final entries = decl.allMatches(src).toList();

  test('UiStr bo\'sh emas', () => expect(entries, isNotEmpty));

  test('UiStr nomlari va qiymatlari noyob', () {
    expect(entries.map((m) => m.group(1)).toSet().length, entries.length);
    expect(entries.map((m) => m.group(2)).toSet().length, entries.length);
  });

  test('lib/ da ishlatilgan har bir UiStr.x e\'lon qilingan', () {
    final declared = entries.map((m) => m.group(1)).toSet();
    final used = RegExp(r'UiStr\.(\w+)');
    final missing = <String>{};
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (f.path.endsWith('strings_ui.dart')) continue; // `UiStr._()` konstruktori
      for (final m in used.allMatches(f.readAsStringSync())) {
        if (!declared.contains(m.group(1))) missing.add('${f.path}: ${m.group(1)}');
      }
    }
    expect(missing, isEmpty, reason: missing.join('\n'));
  });
}
