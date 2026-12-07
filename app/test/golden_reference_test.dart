import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:madeena_app/app/app.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';

void main() {
  testWidgets('App renders Home screen at 360x800 and 412x915 without overflow', (tester) async {
    SharedPreferences.setMockInitialValues({
      'tracker-prefs': '{"theme":"light","sound":true,"vibe":true,"gsync":true,"dk":"19:00","lt":"06:00","lang":"uz"}',
    });
    final sp = await SharedPreferences.getInstance();

    for (final size in const [Size(360, 800), Size(412, 915)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(sp)],
          child: const MadeenaApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bosh sahifa'), findsWidgets);
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
