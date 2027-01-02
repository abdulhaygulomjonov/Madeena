import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/theme/app_tokens.dart';

void main() {
  testWidgets('AppTokens light and dark extensions mount cleanly', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light().copyWith(extensions: const [AppTokens.light]),
        darkTheme: ThemeData.dark().copyWith(extensions: const [AppTokens.dark]),
        home: Builder(
          builder: (context) {
            final t = context.tokens;
            return ColoredBox(color: t.bg, child: const SizedBox(width: 24, height: 24));
          },
        ),
      ),
    );
    expect(find.byType(ColoredBox), findsOneWidget);
  });
}
