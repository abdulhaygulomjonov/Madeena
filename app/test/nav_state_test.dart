import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/router.dart';

void main() {
  test('boshlang‘ich holat: bosh sahifa va pastki panel', () {
    final n = NavNotifier();
    expect(n.debugState.tab, MainTab.home);
    expect(n.debugState.showBottomBar, isTrue);
  });

  test('jadvaldan orqaga: avval ro‘yxat, keyin bosh sahifa', () {
    final n = NavNotifier()..openTable(7);
    expect(n.debugState.openTableId, 7);
    n.backApp();
    expect(n.debugState.openTableId, isNull);
    expect(n.debugState.app, MiniApp.tables);
    n.backApp();
    expect(n.debugState.tab, MainTab.home);
  });

  test('mini ilova va sozlamalarda pastki panel yashirin', () {
    final n = NavNotifier()..openApp(MiniApp.zikr);
    expect(n.debugState.showBottomBar, isFalse);
    n.showTab(MainTab.settings);
    expect(n.debugState.showBottomBar, isFalse);
  });

  test('overlay steki tartib bilan yopiladi', () {
    final n = NavNotifier()
      ..pushOverlay('a')
      ..pushOverlay('b');
    expect(n.popOverlay(), isTrue);
    expect(n.debugState.overlayStack, ['a']);
    expect(n.popOverlay(), isTrue);
    expect(n.popOverlay(), isFalse);
  });
}
