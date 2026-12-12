import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/router.dart';

(ProviderContainer, NavNotifier) _nav() {
  final c = ProviderContainer();
  addTearDown(c.dispose);
  return (c, c.read(navProvider.notifier));
}

void main() {
  test('boshlang‘ich holat: bosh sahifa va pastki panel', () {
    final (c, _) = _nav();
    expect(c.read(navProvider).tab, MainTab.home);
    expect(c.read(navProvider).showBottomBar, isTrue);
  });

  test('jadvaldan orqaga: avval ro‘yxat, keyin bosh sahifa', () {
    final (c, n) = _nav();
    n.openTable(7);
    expect(c.read(navProvider).openTableId, 7);
    n.backApp();
    expect(c.read(navProvider).openTableId, isNull);
    expect(c.read(navProvider).app, MiniApp.tables);
    n.backApp();
    expect(c.read(navProvider).tab, MainTab.home);
  });

  test('mini ilova va sozlamalarda pastki panel yashirin', () {
    final (c, n) = _nav();
    n.openApp(MiniApp.zikr);
    expect(c.read(navProvider).showBottomBar, isFalse);
    n.showTab(MainTab.settings);
    expect(c.read(navProvider).showBottomBar, isFalse);
  });

  test('overlay steki tartib bilan yopiladi', () {
    final (c, n) = _nav();
    n.pushOverlay('a');
    n.pushOverlay('b');
    expect(n.popOverlay(), isTrue);
    expect(c.read(navProvider).overlayStack, ['a']);
    expect(n.popOverlay(), isTrue);
    expect(n.popOverlay(), isFalse);
  });
}
