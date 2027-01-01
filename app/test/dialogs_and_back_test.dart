import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/back_handler.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/app/l10n/strings_uz.dart';
import 'package:madeena_app/app/router.dart';
import 'package:madeena_app/core/native_bridge/native_channel.dart';
import 'package:madeena_app/core/widgets/modal_sheet.dart';
import 'package:madeena_app/features/mini_apps/zikr_volume.dart';
import 'package:madeena_app/features/settings/switch_account_dialog.dart';

import 'helpers/test_env.dart';

Future<void> _button(WidgetTester tester, void Function(BuildContext) onTap) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(onPressed: () => onTap(context), child: const Text('och')),
      ),
    ),
  ));
  await tester.tap(find.text('och'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('akkaunt almashtirish: rozilik va bekor qilish', (tester) async {
    for (final (label, expected) in [(UiStr.switchGo, true), (UiStr.sBekor, false)]) {
      bool? result;
      await _button(tester, (c) async => result = await confirmAccountSwitch(c, 'a@b.uz', 'c@d.uz'));
      expect(find.textContaining('a@b.uz → c@d.uz'), findsOneWidget);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(result, expected);
    }
  });

  testWidgets('showAppModal: varaq va dialog ko\'rinishi', (tester) async {
    await _button(tester, (c) => showAppModal<void>(context: c, title: 'Sarlavha', child: const Text('ichi')));
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('ichi'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await _button(
      tester,
      (c) => showAppModal<void>(context: c, title: 'Sarlavha', child: const Text('ichi'), isSheet: false),
    );
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('orqaga tugmasi bosqichma-bosqich ishlaydi', (tester) async {
    final log = <MethodCall>[];
    mockNative(const {}, log);
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: AppBackHandler(child: Scaffold(body: Text('asos')))),
    ));
    final container = ProviderScope.containerOf(tester.element(find.text('asos')));
    final nav = container.read(navProvider.notifier);
    NavState state() => container.read(navProvider);
    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    nav.openTable(1);
    nav.setDrawer(true);
    nav.pushOverlay('x');
    await back();
    expect(state().overlayStack, isEmpty);
    await back();
    expect(state().drawerOpen, isFalse);
    await back();
    expect(state().openTableId, isNull);
    await back();
    expect(state().tab, MainTab.home);

    nav.showTab(MainTab.stats);
    await back();
    expect(state().tab, MainTab.home);

    await back();
    expect(find.text(StringsUz.exitPrompt), findsOneWidget);
    await tester.tap(find.text(StringsUz.exitNo));
    await tester.pumpAndSettle();
    expect(log.where((c) => c.method == 'exitApp'), isEmpty);

    await back();
    await tester.tap(find.text(StringsUz.exitYes));
    await tester.pumpAndSettle();
    expect(log.where((c) => c.method == 'exitApp'), hasLength(1));
  });

  test('zikr ovoz rejimi native holatni o\'qiydi va yozadi', () async {
    final log = <MethodCall>[];
    mockNative({'zkGet': true}, log);
    final n = ZikrVolNotifier(NativeChannel());
    addTearDown(n.dispose);
    await pumpEventQueue();
    // ignore: invalid_use_of_protected_member
    expect(n.state, isTrue);
    await n.setOn(false);
    // ignore: invalid_use_of_protected_member
    expect(n.state, isFalse);
    expect(log.last.method, 'zkSet');
    expect((log.last.arguments as Map)['on'], false);
  });
}
