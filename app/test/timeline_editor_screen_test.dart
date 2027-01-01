import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/core/storage/app_db.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';
import 'package:madeena_app/core/storage/unified_store.dart';
import 'package:madeena_app/features/timeline_editor/timeline_editor_screen.dart';

import 'helpers/app_flow.dart';
import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('vazifa ko\'rinadi va o\'chiriladi', (tester) async {
    usePhoneView(tester, height: 2000);
    mockNative();
    final (sp, prefs) = await mockPrefs({'home-timeline': oneTask('Kitob o\'qish')});
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        appDbProvider.overrideWithValue(FakeAppDb()),
        // O'chirishdan keyin eslatmalar qayta rejalanadi: diskka tegmaydigan ombor.
        unifiedStoreProvider.overrideWithValue(memStore(prefs)),
      ],
      child: const MaterialApp(home: Scaffold(body: TimelineEditorScreen())),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Kitob o\'qish'), findsOneWidget);
    await tester.tap(find.byTooltip(UiStr.sOchirish));
    await tester.pumpAndSettle();
    expect(find.text('Kitob o\'qish'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
