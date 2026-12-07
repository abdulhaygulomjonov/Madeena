import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/router.dart';
import '../../app/theme/app_tokens.dart';
import '../../features/focus/focus_data.dart';
import '../../features/focus/focus_store.dart';
import '../../features/focus/focus_widgets.dart';

class AppTopBar extends ConsumerStatefulWidget {
  final VoidCallback? onOpenShop;
  final VoidCallback? onOpenBadges;
  final VoidCallback? onOpenChars;
  final VoidCallback? onOpenVault;
  final Widget? extraCenter;

  const AppTopBar({
    super.key,
    this.onOpenShop,
    this.onOpenBadges,
    this.onOpenChars,
    this.onOpenVault,
    this.extraCenter,
  });

  @override
  ConsumerState<AppTopBar> createState() => _AppTopBarState();
}

class _AppTopBarState extends ConsumerState<AppTopBar> {
  Timer? _vaultHoldTimer;

  @override
  void dispose() {
    _vaultHoldTimer?.cancel();
    super.dispose();
  }

  String _titleFor(NavState nav) {
    if (nav.inMiniApp) {
      return switch (nav.app) {
        MiniApp.zikr => StringsUz.titleZikr,
        MiniApp.tables => StringsUz.titleTables,
        MiniApp.dates => StringsUz.titleDates,
        MiniApp.acts => StringsUz.titleActs,
        MiniApp.mut => StringsUz.titleDaloil,
        MiniApp.lib => StringsUz.titleMutolaa,
        MiniApp.sunnat => 'Sunnat',
        MiniApp.quron => 'Qur’on',
        MiniApp.tazkiyatun => 'Tazkiyatun nafs',
        MiniApp.mujoohadat => 'Mujoohadat ush-Shaytoon',
        MiniApp.iymon => 'Iymon',
        MiniApp.islom => 'Islom',
        MiniApp.ehson => 'Ehson',
        MiniApp.calculator => StringsUz.titleCalculator,
        MiniApp.notes => StringsUz.titleNotes,
        MiniApp.exportData => StringsUz.titleExport,
        MiniApp.vault => 'Yashirin ombor',
        MiniApp.launcher => 'Hamma ilovalar',
        MiniApp.none => StringsUz.appName,
      };
    }
    return switch (nav.tab) {
      MainTab.home => StringsUz.tabHome,
      MainTab.tasks => StringsUz.tabTasks,
      MainTab.focus => StringsUz.tabFocus,
      MainTab.stats => StringsUz.tabStats,
      MainTab.f40 => StringsUz.tabF40,
      MainTab.apps => StringsUz.titleApps,
      MainTab.settings => StringsUz.titleSettings,
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final nav = ref.watch(navProvider);
    final notifier = ref.read(navProvider.notifier);
    final isBack = nav.inMiniApp || nav.tab == MainTab.settings;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: Row(
        children: [
          IconButton(
            onPressed: () {
              if (nav.inMiniApp) {
                notifier.backApp();
              } else if (nav.tab == MainTab.settings) {
                notifier.showTab(MainTab.home);
              } else {
                notifier.setDrawer(true);
              }
            },
            icon: Icon(
              isBack ? Icons.arrow_back_rounded : Icons.menu_rounded,
              color: t.tx,
              size: 26,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              _titleFor(nav),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.tx,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
          ),
          if (widget.extraCenter != null) ...[
            widget.extraCenter!,
            const SizedBox(width: 4),
          ],
          if (nav.tab == MainTab.focus && !nav.inMiniApp) ...[
            IconButton(
              onPressed: widget.onOpenShop,
              icon: FocusIcon(FocusGlyph.cart, color: t.tx),
            ),
            IconButton(
              onPressed: widget.onOpenBadges,
              icon: FocusIcon(FocusGlyph.trophy, color: t.tx),
            ),
            GestureDetector(
              onTap: widget.onOpenChars,
              child: Container(
                width: 34,
                height: 34,
                margin: const EdgeInsets.only(right: 4),
                decoration: BoxDecoration(
                  color: t.card,
                  shape: BoxShape.circle,
                  border: Border.all(color: t.bd),
                ),
                child: ClipOval(
                  child: Image.asset(
                    charAsset(ref.watch(focusProvider.select((f) => f.character))),
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Icon(Icons.favorite, color: t.ac, size: 18),
                  ),
                ),
              ),
            ),
          ] else ...[
            Listener(
              onPointerDown: (_) {
                _vaultHoldTimer?.cancel();
                _vaultHoldTimer = Timer(const Duration(seconds: 20), () {
                  widget.onOpenVault?.call();
                });
              },
              onPointerUp: (_) => _vaultHoldTimer?.cancel(),
              onPointerCancel: (_) => _vaultHoldTimer?.cancel(),
              child: GestureDetector(
                onTap: () => notifier.showTab(MainTab.home),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Icon(Icons.home_outlined, color: t.tx, size: 24),
                ),
              ),
            ),
            IconButton(
              onPressed: () => notifier.openApp(MiniApp.acts),
              icon: Icon(Icons.calendar_today_outlined, color: t.tx, size: 22),
            ),
          ],
        ],
      ),
    );
  }
}
