import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/widgets/madeena_icons.dart';

void main() {
  testWidgets('MadeenaIcon excludes semantics when decorative and labels when provided',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              MadeenaIcon(MadeenaGlyph.today),
              MadeenaIcon(MadeenaGlyph.today, semanticLabel: 'Bugun'),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(ExcludeSemantics), findsWidgets);
    expect(find.bySemanticsLabel('Bugun'), findsOneWidget);
  });
}
