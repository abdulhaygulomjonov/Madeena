import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/features/onboarding/permission_gate.dart';
import 'package:madeena_app/features/onboarding/splash_gate.dart';

import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('splash qisqa vaqtdan keyin yo\'qoladi', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashGate(child: Text('ichki'))));
    expect(find.byType(Image), findsOneWidget);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.byType(Image), findsNothing);
    expect(find.text('ichki'), findsOneWidget);
  });

  Future<void> open(WidgetTester tester, Map<String, Object> initial, List<MethodCall> log) async {
    usePhoneView(tester);
    mockNative({'permState': '{"notif":false}'}, log);
    final (sp, prefs) = await mockPrefs(initial);
    await tester.pumpWidget(harness(
      sp: sp,
      store: memStore(prefs),
      child: const Stack(children: [PermissionGate()]),
    ));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('ruxsat so\'raladi va keyinga qoldirish mumkin', (tester) async {
    final log = <MethodCall>[];
    await open(tester, const {}, log);
    await tester.tap(find.text('Ruxsat berish'));
    await tester.pump();
    final call = log.firstWhere((m) => m.method == 'perm');
    expect((call.arguments as Map)['which'], 'notif');
    await tester.tap(find.text(UiStr.sKeyinroq));
    await tester.pump();
    expect(find.text('Ruxsat berish'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('bir marta ko\'rsatilgan bo\'lsa qayta so\'ralmaydi', (tester) async {
    final log = <MethodCall>[];
    await open(tester, const {'g-perm-intro': '1'}, log);
    expect(find.text('Ruxsat berish'), findsNothing);
    expect(log.where((m) => m.method == 'permState'), isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
