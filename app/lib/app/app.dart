import '../core/models/keys.dart';
import '../core/app_log.dart';
import '../core/utils/perf.dart';
import 'dart:async';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import '../features/calendar/calendar_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/cloud/cloud_sync_service.dart';
import '../core/cloud/account_sync.dart';
import '../core/cloud/sync_status_bar.dart';
import '../core/native_bridge/native_channel.dart';
import '../core/storage/prefs_store.dart';
import '../core/utils/prayer_times.dart';
import '../core/storage/record_db.dart';
import '../core/widgets/bottom_nav.dart';
import '../core/widgets/top_bar.dart';
import '../features/assistive/assist_host.dart';
import '../features/calculator/calculator_screen.dart';
import '../features/dates/dates_screen.dart';
import '../features/drawer_apps/app_drawer.dart';
import '../features/drawer_apps/apps_screen.dart';
import '../features/focus/focus_screen.dart';
import '../features/focus/focus_shop.dart';
import '../features/focus/focus_store.dart';
import '../features/home/home_screen.dart';
import '../features/library/daloil_screen.dart';
import '../features/mini_apps/zikr_screen.dart';
import '../features/notes/notes_screen.dart';
import '../features/notifications/notif_service.dart';
import '../features/onboarding/onboarding_overlay.dart';
import '../features/onboarding/permission_gate.dart';
import '../features/onboarding/splash_gate.dart';
import '../features/settings/settings_screen.dart';
import '../features/stats/stats_screen.dart';
import '../core/storage/unified_store.dart';
import '../features/tables/original_tables_screen.dart';
import '../features/tasks/tasks_screen.dart';
import '../features/timeline_editor/timeline_editor_screen.dart';
import '../features/onboarding/lock_gate.dart';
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
  final _navigatorKey = GlobalKey<NavigatorState>();
  Timer? _autoThemeTimer;
  DateTime _now = DateTime.now();
  Brightness? _lastSyncedBrightness;
  StreamSubscription? _eventSub;
  StreamSubscription? _storeSub;
  Timer? _notifDebounce;
  Timer? _dbTestTimer;
  DateTime? _pausedAt;
  static const _lockGrace = Duration(seconds: 10);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Perf.start();
    _autoThemeTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      final prefs = ref.read(prefsProvider);
      final changed = prefs.theme == 'auto' &&
          AppTheme.isAutoDark(prefs.dk, prefs.lt, _now) != AppTheme.isAutoDark(prefs.dk, prefs.lt, now);
      _now = now;
      // Tema o'zgarmasa MaterialApp'ni qayta qurish shart emas.
      if (changed) setState(() {});
    });
    Future.microtask(() async {
      ref.read(homeTimelineProvider.notifier); // timeline + vidjet sinxroni
      ref.read(accountSyncProvider); // Google akkaunt holati boshidanoq yuklansin
      ref.read(cloudSyncProvider.notifier).start();
      final notifSvc = ref.read(notifServiceProvider);
      // PIN qulfi darhol qo'yiladi (kalit sozlamalardan o'qiladi, yuklashni kutish shart emas).
      final pin = ref.read(prefsStoreProvider).getString('tracker-auth') ?? '';
      if (pin.isNotEmpty && mounted) {
        ref.read(navProvider.notifier).setUnlocked(false);
      }
      // Og'ir ishlar (fayl o'qish, eslatmalarni rejalash) birinchi kadr chizilgandan keyin boshlanadi.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      await Perf.op('ensureLoaded', () => ref.read(unifiedStoreProvider).ensureLoaded());
      if (!mounted) return;
      await _showRecoveryNotice();
      if (!mounted) return;
      // Tajriba sinovi foydalanuvchi telefonida (release) ishlamaydi.
      if (!kReleaseMode) _dbTestTimer = Timer(const Duration(seconds: 15), _testDb);
      await notifSvc.syncLivePrayerNotification();
      await notifSvc.syncAllNotifications();
      _storeSub = ref.read(unifiedStoreProvider).changes.listen((_) {
        _notifDebounce?.cancel();
        _notifDebounce = Timer(const Duration(seconds: 5), () {
          if (!mounted) return;
          // Jadval/qayd tahriri eslatmalarga ta'sir qilmaydi: qayta hisoblanmaydi.
          final key = _notifKey();
          if (key == _lastNotifKey) return;
          _lastNotifKey = key;
          ref.read(notifServiceProvider).syncAllNotifications();
        });
      });
      await _handlePendingAst(); // ilova yopiq paytda menyudan tanlangan amal
    });
    _eventSub = nativeEvents.listen((raw) {
      if (raw is! Map) return;
      final type = raw[K.type]?.toString();
      if (type == 'astPoll') {
        _handlePendingAst();
      }
    });
  }

  /// Yangi bazani haqiqiy ma'lumot bilan sinaydi; asl faylga tegmaydi.
  Future<void> _testDb() async {
    if (!mounted) return;
    final prefs = ref.read(prefsStoreProvider);
    // Sinov bir marta o'tsa yetarli: har ochilishda butun bazani qayta yozmaymiz.
    if ((prefs.getString('db-test') ?? '').startsWith('Muvaffaqiyatli')) return;
    final env = ref.read(unifiedStoreProvider).env;
    final watch = Stopwatch()..start();
    String result;
    RecordDb? db;
    try {
      db = await RecordDb.open();
      final n = await db.migrate(env);
      result = 'Muvaffaqiyatli: $n yozuv, ${watch.elapsedMilliseconds} ms';
    } catch (e) {
      result = 'Xato: $e';
    } finally {
      await db?.close();
    }
    await prefs.setString('db-test', result.length > 200 ? result.substring(0, 200) : result);
  }

  /// Baza o'qilmay qolgan bo'lsa, foydalanuvchiga bir marta aytiladi.
  Future<void> _showRecoveryNotice() async {
    final prefs = ref.read(prefsStoreProvider);
    if (prefs.getString(UnifiedStore.noticeKey) != '1') return;
    await prefs.remove(UnifiedStore.noticeKey);
    final ctx = _navigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return;
    unawaited(showDialog<void>(
      context: ctx,
      builder: (d) => AlertDialog(
        title: const Text('Ma’lumotlar tiklandi'),
        content: const Text(
          'Asosiy bazani o’qib bo’lmadi. Zaxira nusxa yoki bo’sh holat ochildi. '
          'Yozuvlaringizni tekshiring; kerak bo’lsa eksport faylidan qayta yuklang.',
        ),
        actions: [TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Tushundim'))],
      ),
    ));
  }

  String? _lastNotifKey;

  String _notifKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}|${PrayerLocation.current.id}${PrayerLocation.current.lat},${PrayerLocation.current.lng}${PrayerLocation.adjust}|'
        '${[for (final k in ['dates', 'blocks', 'acts', 'bdone']) ref.read(unifiedStoreProvider).getData(k)]}|'
        '${ref.read(prefsStoreProvider).getString('home-timeline')}';
  }

  Future<void> _handlePendingAst() async {
    final k = await ref.read(nativeChannelProvider).astTake();
    if (k.isEmpty || !mounted) return;
    _navigatorKey.currentState?.popUntil((r) => r.isFirst);
    if (k == 'dl') ref.read(navProvider.notifier).openApp(MiniApp.mut);
    if (k == 'nt') ref.read(navProvider.notifier).openApp(MiniApp.notes);
    if (k == 'tl') ref.read(navProvider.notifier).openApp(MiniApp.acts);
  }

  /// Qulf paytida "orqaga" ostidagi ko'rinmas sahifalarni yopib yubormasin.
  /// Bu kuzatuvchi `MaterialApp`nikidan oldin ro'yxatga olingan, shuning uchun
  /// birinchi bo'lib so'raladi.
  @override
  Future<bool> didPopRoute() async => !ref.read(navProvider).unlocked;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && mounted) {
      _pausedAt ??= DateTime.now();
      unawaited(ref.read(cloudSyncProvider.notifier).syncAll().catchError((Object e, StackTrace st) { AppLog.error(e, st, 'app.pause_sync'); }));
      ref.read(cloudSyncProvider.notifier).pauseProbe();
    }
    if (state == AppLifecycleState.resumed && mounted) {
      ref.read(cloudSyncProvider.notifier).resumeProbe();
      ref.invalidate(exactAlarmProvider);
      unawaited(ref.read(cloudSyncProvider.notifier).syncAll().catchError((Object e, StackTrace st) { AppLog.error(e, st, 'app.resume_sync'); }));
      // PIN: ilovadan chiqib 10 soniya ichida qaytsa, qulf so'ralmaydi
      final left = _pausedAt;
      _pausedAt = null;
      if (left != null && DateTime.now().difference(left) >= _lockGrace) {
        final pin = ref.read(prefsStoreProvider).getString('tracker-auth') ?? '';
        if (pin.isNotEmpty) {
          ref.read(navProvider.notifier).setUnlocked(false);
        }
      }
      setState(() => _now = DateTime.now());
      ref.read(notifServiceProvider).syncLivePrayerNotification();
      ref.read(homeTimelineProvider.notifier).applyWidgetQueue();
      _handlePendingAst();
    }
  }

  @override
  void dispose() {
    _dbTestTimer?.cancel();
    Perf.stop();
    _autoThemeTimer?.cancel();
    _eventSub?.cancel();
    _storeSub?.cancel();
    _notifDebounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    if (mounted) setState(() {});
  }

  Brightness _resolveBrightness(UserPrefs prefs) {
    switch (prefs.theme) {
      case 'dark':
        return Brightness.dark;
      case 'light':
        return Brightness.light;
      case 'system':
        return WidgetsBinding.instance.platformDispatcher.platformBrightness;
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
    final hex = isLight ? '#FBF9F4' : '#0C1613';
    final rgb = isLight ? 'rgb(251, 249, 244)' : 'rgb(12, 22, 19)';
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
      navigatorKey: _navigatorKey,
      builder: (context, child) => LockGate(
        child: AssistHost(
          navigatorKey: _navigatorKey,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
      home: const SplashGate(
        child: AppBackHandler(
          child: _MadeenaShell(),
        ),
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
        MiniApp.calculator => const CalculatorScreen(),
        MiniApp.notes => const NotesScreen(),
        MiniApp.calendar => const CalendarScreen(),
        MiniApp.tables => const OriginalTablesScreen(),
        MiniApp.none => const HomeScreen(),
      };
    }

    return switch (nav.tab) {
      MainTab.home => const HomeScreen(),
      MainTab.tasks => const TasksScreen(),
      MainTab.focus => const FocusScreen(),
      MainTab.stats => const StatsScreen(),
      MainTab.apps => const AppsScreen(),
      MainTab.settings => const SettingsScreen(),
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final nav = ref.watch(navProvider);
    Perf.screen(nav.inMiniApp ? nav.app.name : nav.tab.name);
    // Fokus seansi ketayotganda — to'liq ekran (yuqori panel va pastki menyu yo'q).
    final fullFocus = ref.watch(focusProvider.select((f) => f.run != null && f.timerOpen)) &&
        !nav.inMiniApp &&
        nav.tab == MainTab.focus;

    if (!nav.unlocked) {
      return const SizedBox.shrink(); // qulf ekranini LockGate chizadi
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
                if (!fullFocus && !(nav.tab == MainTab.apps && nav.app == MiniApp.tables && nav.openTableId != null))
                  AppTopBar(
                    onOpenShop: () => showStoreModal(context, ref, initialTab: 0),
                    onOpenBadges: () => showStoreModal(context, ref, initialTab: 1),
                    onOpenChars: () => showStoreModal(context, ref, initialTab: 2),
                  ),
                if (!fullFocus && !(nav.tab == MainTab.apps && nav.app == MiniApp.tables && nav.openTableId != null))
                  const SyncStatusPill(),
                Expanded(child: _TabCache(nav: nav, other: _buildBody)),
              ],
            ),
          ),
          if (nav.showBottomBar && !fullFocus)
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
          const PermissionGate(),
          const OnboardingOverlay(),
        ],
      ),
      ),
    );
  }
}

/// Asosiy bo'limlar bir marta quriladi va xotirada qoladi: qayta o'tish bir zumda.
/// Ko'rinmayotgan bo'limning animatsiyalari to'xtatiladi.
class _TabCache extends StatefulWidget {
  final NavState nav;
  final Widget Function(NavState) other;
  const _TabCache({required this.nav, required this.other});

  @override
  State<_TabCache> createState() => _TabCacheState();
}

class _TabCacheState extends State<_TabCache> {
  static const _cached = [MainTab.home, MainTab.tasks, MainTab.focus, MainTab.stats];
  final _visited = <MainTab>{};

  @override
  Widget build(BuildContext context) {
    final nav = widget.nav;
    final current = !nav.inMiniApp && _cached.contains(nav.tab) ? nav.tab : null;
    if (current != null) _visited.add(current);
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final tab in _cached)
          if (_visited.contains(tab))
            Offstage(
              key: ValueKey(tab),
              offstage: tab != current,
              child: TickerMode(enabled: tab == current, child: widget.other(NavState(tab: tab))),
            ),
        if (current == null) KeyedSubtree(key: const ValueKey('other'), child: widget.other(nav)),
      ],
    );
  }
}
