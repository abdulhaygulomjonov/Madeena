import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/core/utils/perf.dart';
import 'package:madeena_app/core/widgets/rich_text_editor.dart';
import 'package:madeena_app/features/timeblock/time_block_consts.dart';

import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('muharrir: hammasini tanlab qalin qiladi', (tester) async {
    usePhoneView(tester);
    var text = '';
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: RichTextMarkerEditor(initialText: 'abc', onChanged: (v) => text = v)),
    ));
    await tester.tap(find.text(UiStr.sHammasiniTanlash));
    await tester.pump();
    await tester.tap(find.text('B'));
    await tester.pump();
    expect(text, '**abc**');
  });

  testWidgets('muharrir: faqat o\'qish rejimida tugmalar yo\'q', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: RichTextMarkerEditor(initialText: 'abc', readOnly: true, onChanged: (_) {})),
    ));
    expect(find.text('B'), findsNothing);
    expect(find.text('abc'), findsOneWidget);
  });

  test('Perf amallarni sanaydi va xatoda ham natija yozadi', () async {
    Perf.reset();
    Perf.note('qurilma', 'sinov');
    expect(await Perf.op('ish', () async => 5), 5);
    await expectLater(Perf.op('ish', () async => throw StateError('x')), throwsStateError);
    final report = Perf.report('yo\'q');
    expect(report, contains('ish: 2x'));
    expect(report, contains('qurilma: sinov'));
  });

  test('kun jadvali ranglari va stiker toifalari to\'g\'ri', () {
    final hex = RegExp(r'^#[0-9A-Fa-f]{6}$');
    for (final c in [...kTbPalette, ...kTbDefaultCols]) {
      expect(hex.hasMatch(c), isTrue, reason: c);
    }
    expect(kTbIcons.values.every((p) => p.startsWith('M')), isTrue);
    final names = kTbStickerCats.map((c) => c.$1).toList();
    expect(names.toSet(), hasLength(names.length));
  });
}
