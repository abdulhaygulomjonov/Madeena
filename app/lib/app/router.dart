import 'package:flutter_riverpod/flutter_riverpod.dart';

enum MainTab { home, tasks, focus, stats, f40, apps, settings }

enum MiniApp {
  none,
  zikr,
  tables,
  dates,
  acts,
  mut,
  lib,
  sunnat,
  quron,
  tazkiyatun,
  mujoohadat,
  iymon,
  islom,
  ehson,
  calculator,
  notes,
  exportData,
  vault,
  launcher,
}

class NavState {
  final MainTab tab;
  final MiniApp app;
  final int? openTableId;
  final bool drawerOpen;
  final List<String> overlayStack;
  final bool unlocked;

  const NavState({
    this.tab = MainTab.home,
    this.app = MiniApp.none,
    this.openTableId,
    this.drawerOpen = false,
    this.overlayStack = const [],
    this.unlocked = true,
  });

  bool get inMiniApp => tab == MainTab.apps && app != MiniApp.none;
  bool get showBottomBar => !inMiniApp && tab != MainTab.settings;

  NavState copyWith({
    MainTab? tab,
    MiniApp? app,
    int? openTableId,
    bool clearTableId = false,
    bool? drawerOpen,
    List<String>? overlayStack,
    bool? unlocked,
  }) {
    return NavState(
      tab: tab ?? this.tab,
      app: app ?? this.app,
      openTableId: clearTableId ? null : (openTableId ?? this.openTableId),
      drawerOpen: drawerOpen ?? this.drawerOpen,
      overlayStack: overlayStack ?? this.overlayStack,
      unlocked: unlocked ?? this.unlocked,
    );
  }
}

class NavNotifier extends StateNotifier<NavState> {
  NavNotifier() : super(const NavState());

  void showTab(MainTab tab) {
    state = state.copyWith(
      tab: tab,
      app: MiniApp.none,
      clearTableId: true,
      drawerOpen: false,
    );
  }

  void openApp(MiniApp app) {
    state = state.copyWith(
      tab: MainTab.apps,
      app: app,
      drawerOpen: false,
    );
  }

  void openTable(int tableId) {
    state = state.copyWith(
      tab: MainTab.apps,
      app: MiniApp.tables,
      openTableId: tableId,
    );
  }

  void backApp() {
    if (state.app == MiniApp.tables && state.openTableId != null) {
      state = state.copyWith(clearTableId: true);
      return;
    }
    state = state.copyWith(
      tab: MainTab.home,
      app: MiniApp.none,
      clearTableId: true,
    );
  }

  void setDrawer(bool open) {
    state = state.copyWith(drawerOpen: open);
  }

  void pushOverlay(String id) {
    state = state.copyWith(overlayStack: [...state.overlayStack, id]);
  }

  bool popOverlay() {
    if (state.overlayStack.isEmpty) return false;
    final next = [...state.overlayStack]..removeLast();
    state = state.copyWith(overlayStack: next);
    return true;
  }

  void setUnlocked(bool unlocked) {
    state = state.copyWith(unlocked: unlocked);
  }
}

final navProvider = StateNotifierProvider<NavNotifier, NavState>((ref) {
  return NavNotifier();
});
