import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/app_log.dart';
import 'package:madeena_app/features/calculator/calculator_screen.dart';

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  AppLog.clear();
  await tester.pumpWidget(const MaterialApp(home: Scaffold(body: CalculatorScreen())));
}

Future<void> _tap(WidgetTester tester, List<String> keys) async {
  for (final k in keys) {
    await tester.tap(find.text(k));
    await tester.pump();
  }
}

void main() {
  divisionByZeroTests();
  testWidgets('7 + 5 = 12 jonli natija', (tester) async {
    await _pump(tester);
    await _tap(tester, ['7', '+', '5']);
    expect(find.text('12'), findsOneWidget);
  });

  testWidgets('10 ÷ 4 = 2.5 (ortiqcha nollarsiz)', (tester) async {
    await _pump(tester);
    await _tap(tester, ['1', '0', '÷', '4']);
    expect(find.text('2.5'), findsOneWidget);
  });

  testWidgets('C ekranni tozalaydi', (tester) async {
    await _pump(tester);
    await _tap(tester, ['9']);
    expect(find.text('9'), findsNWidgets(3)); // tugma + ifoda + natija
    await _tap(tester, ['C']);
    expect(find.text('9'), findsOneWidget); // faqat tugma
  });

  testWidgets('⌫ oxirgi belgini o\'chiradi', (tester) async {
    await _pump(tester);
    await _tap(tester, ['1', '2']);
    expect(find.text('12'), findsNWidgets(2));
    await _tap(tester, ['⌫']);
    expect(find.text('12'), findsNothing);
  });

  testWidgets('tugallanmagan ifoda xato logini to\'ldirmaydi', (tester) async {
    await _pump(tester);
    await _tap(tester, ['.']);
    expect(AppLog.recent, isEmpty);
  });
}

void divisionByZeroTests() {
  testWidgets('0 ga bo‘lish raqam ko‘rsatmaydi', (tester) async {
    await _pump(tester);
    await _tap(tester, ['8', '÷', '0']);
    expect(find.text('—'), findsOneWidget);
  });
}
