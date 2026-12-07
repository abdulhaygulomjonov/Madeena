import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/native_bridge/native_channel.dart';
import '../core/storage/prefs_store.dart';
import '../core/widgets/bottom_nav.dart';
import '../core/widgets/top_bar.dart';
import '../features/calculator/calculator_screen.dart';
import '../features/dates/dates_screen.dart';
import '../features/drawer_apps/app_drawer.dart';
import '../features/drawer_apps/apps_screen.dart';
import '../features/export/export_screen.dart';
import '../features/focus/focus_screen.dart';
import '../features/focus/focus_shop.dart';
import '../features/focus/focus_store.dart';
import '../features/forty_days/forty_days_screen.dart';
import '../features/home/home_screen.dart';
import '../features/launcher/launcher_screen.dart';
import '../features/library/daloil_screen.dart';
import '../features/library/mutolaa_screen.dart';
import '../features/mini_apps/group_journal_screen.dart';
import '../features/mini_apps/zikr_screen.dart';
import '../features/notes/notes_screen.dart';
import '../features/notifications/notif_service.dart';
import '../features/onboarding/pin_lock_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/stats/stats_screen.dart';
import '../features/tables/table_grid_screen.dart';
import '../features/tables/tables_list_screen.dart';
import '../features/tasks/tasks_screen.dart';
import '../features/timeline_editor/timeline_editor_screen.dart';
import '../features/vault/vault_screen.dart';
import 'back_handler.dart';
import 'l10n/strings_uz.dart';
import 'router.dart';
import 'theme/app_theme.dart';
import 'theme/app_tokens.dart';

class MadeenaApp extends ConsumerStatefulWidget {
  const MadeenaApp({super.key});

  @override
  ConsumerState<MadeenaApp> createState() => _MadeenaAppState();
}

class _MadeenaAppState extends ConsumerState<MadeenaApp> with WidgetsBindingObserver {
  static const EventChannel _events = EventChannel('uz.sanalar.app/native_events');
  Timer? _autoThemeTimer;
  DateTime _now = DateTime.now();
  Brightness? _lastSyncedBrightness;
  StreamSubscription? _eventSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _autoThemeTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    Future.microtask(() async {
      final notifSvc = ref.read(notifServiceProvider);
      await notifSvc.syncLivePrayerNotification();
      await notifSvc.syncAllNotifications();
    });
    _eventSub = _events.receiveBroadcastStream().listen((raw) {
      if (raw is! Map) return;
      final type = raw['type']?.toString();
      if (type == 'hmHome') {
        ref.read(navProvider.notifier).openApp(MiniApp.launcher);
      } else if (type == 'astPoll') {
        _handlePendingAst();
      }
    });
  }

  Future<void> _handlePendingAst() async {
    final k = await ref.read(nativeChannelProvider).astTake();
    if (k == 'dl') ref.read(navProvider.notifier).openApp(MiniApp.mut);
    if (k == 'nt') ref.read(navProvider.notifier).openApp(MiniApp.notes);
    if (k == 'tl') ref.read(navProvider.notifier).openApp(MiniApp.acts);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() => _now = DateTime.now());
      ref.read(notifServiceProvider).syncLivePrayerNotification();
    }
  }

  @override
  void dispose() {
    _autoThemeTimer?.cancel();
    _eventSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Brightness _resolveBrightness(UserPrefs prefs) {
    switch (prefs.theme) {
      case 'dark':
        return Brightness.dark;
      case 'light':
        return Brightness.light;
      case 'auto':
      default:
        return AppTheme.isAutoDark(prefs.dk, prefs.lt, _now)
            ? Brightness.dark
            : Brightness.light;
    }
  }

  void _syncNativeChrome(Brightness brightness) {
    if (_lastSyncedBrightness == brightness) return;
    _lastSyncedBrightness = brightness;
    final native = ref.read(nativeChannelProvider);
    final isLight = brightness == Brightness.light;
    final hex = isLight ? '#F5EADB' : '#0C121E';
    final rgb = isLight ? 'rgb(245, 234, 219)' : 'rgb(12, 18, 30)';
    native.winBg(rgb);
    native.bar(top: hex, topLight: isLight, bot: hex, botLight: isLight);
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(prefsProvider);
    final brightness = _resolveBrightness(prefs);
    _syncNativeChrome(brightness);
    final colorTheme = ref.watch(focusProvider.select((f) => f.colorTheme));
    final theme = AppTheme.build(brightness: brightness, colorTheme: colorTheme);

    return MaterialApp(
      title: StringsUz.appName,
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: const AppBackHandler(
        child: _MadeenaShell(),
      ),
    );
  }
}

class _MadeenaShell extends ConsumerWidget {
  const _MadeenaShell();

  Widget _buildBody(NavState nav) {
    if (nav.inMiniApp) {
      return switch (nav.app) {
        MiniApp.zikr => const ZikrScreen(),
        MiniApp.dates => const DatesScreen(),
        MiniApp.acts => const TimelineEditorScreen(),
        MiniApp.mut => const DaloilScreen(),
        MiniApp.lib => const MutolaaScreen(),
        MiniApp.sunnat => const GroupJournalScreen(moduleKey: 'sn', moduleTitle: 'Sunnat'),
        MiniApp.quron => const GroupJournalScreen(moduleKey: 'qr', moduleTitle: 'Qur’on'),
        MiniApp.tazkiyatun => const GroupJournalScreen(moduleKey: 'tn', moduleTitle: 'Tazkiyatun nafs'),
        MiniApp.mujoohadat => const GroupJournalScreen(moduleKey: 'mj', moduleTitle: 'Mujoohadat ush-Shaytoon'),
        MiniApp.iymon => const GroupJournalScreen(moduleKey: 'imn', moduleTitle: 'Iymon'),
        MiniApp.islom => const GroupJournalScreen(moduleKey: 'isl', moduleTitle: 'Islom'),
        MiniApp.ehson => const GroupJournalScreen(moduleKey: 'eh', moduleTitle: 'Ehson'),
        MiniApp.calculator => const CalculatorScreen(),
        MiniApp.notes => const NotesScreen(),
        MiniApp.exportData => const ExportScreen(),
        MiniApp.vault => const VaultScreen(),
        MiniApp.tables => nav.openTableId != null
            ? TableGridScreen(tableId: nav.openTableId!)
            : const TablesListScreen(),
        MiniApp.launcher => const LauncherScreen(),
        MiniApp.none => const HomeScreen(),
      };
    }

    return switch (nav.tab) {
      MainTab.home => const HomeScreen(),
      MainTab.tasks => const TasksScreen(),
      MainTab.focus => const FocusScreen(),
      MainTab.stats => const StatsScreen(),
      MainTab.f40 => const FortyDaysScreen(),
      MainTab.apps => const AppsScreen(),
      MainTab.settings => const SettingsScreen(),
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final nav = ref.watch(navProvider);

    if (!nav.unlocked) {
      return const PinLockScreen();
    }

    return FocusEventHost(
      child: Scaffold(
      backgroundColor: t.bg,
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                AppTopBar(
                  onOpenShop: () => showStoreModal(context, ref, initialTab: 0),
                  onOpenBadges: () => showStoreModal(context, ref, initialTab: 1),
                  onOpenChars: () => showStoreModal(context, ref, initialTab: 2),
                  onOpenVault: () => ref.read(navProvider.notifier).openApp(MiniApp.vault),
                ),
                Expanded(child: _buildBody(nav)),
              ],
            ),
          ),
          if (nav.showBottomBar)
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                child: AppBottomNav(),
              ),
            ),
          if (nav.drawerOpen) const AppDrawer(),
        ],
      ),
      ),
    );
  }
}
