import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/router.dart';
import '../../app/theme/app_tokens.dart';
import '../../features/focus/focus_data.dart';
import '../../features/focus/focus_store.dart';
import '../../features/focus/focus_widgets.dart';
import 'timeline_glyph.dart';
import '../../app/l10n/strings_ui.dart';

class AppTopBar extends ConsumerStatefulWidget {
  final VoidCallback? onOpenShop;
  final VoidCallback? onOpenBadges;
  final VoidCallback? onOpenChars;
  final Widget? extraCenter;

  const AppTopBar({
    super.key,
    this.onOpenShop,
    this.onOpenBadges,
    this.onOpenChars,
    this.extraCenter,
  });

  @override
  ConsumerState<AppTopBar> createState() => _AppTopBarState();
}

class _AppTopBarState extends ConsumerState<AppTopBar> {
  String _titleFor(NavState nav) {
    if (nav.inMiniApp) {
      return switch (nav.app) {
        MiniApp.zikr => StringsUz.titleZikr,
        MiniApp.tables => StringsUz.titleTables,
        MiniApp.dates => StringsUz.titleDates,
        MiniApp.acts => StringsUz.titleActs,
        MiniApp.mut => StringsUz.titleDaloil,
        MiniApp.calculator => StringsUz.titleCalculator,
        MiniApp.notes => StringsUz.titleNotes,
        MiniApp.calendar => StringsUz.titleCalendar,
        MiniApp.none => StringsUz.appName,
      };
    }
    return switch (nav.tab) {
      MainTab.home => StringsUz.tabHome,
      MainTab.tasks => StringsUz.tabTasks,
      MainTab.focus => StringsUz.tabFocus,
      MainTab.stats => StringsUz.tabStats,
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
            tooltip: (nav.inMiniApp || nav.tab == MainTab.settings) ? UiStr.a11yOrqaga : UiStr.sMenyu,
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
              tooltip: UiStr.sDokon,
              onPressed: widget.onOpenShop,
              icon: FocusIcon(FocusGlyph.cart, color: t.tx),
            ),
            IconButton(
              tooltip: UiStr.sYutuqlar,
              onPressed: widget.onOpenBadges,
              icon: FocusIcon(FocusGlyph.trophy, color: t.tx),
            ),
            Tooltip(
              message: UiStr.sQahramonTanlash,
              child: Semantics(
                button: true,
                label: UiStr.sQahramonTanlash,
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: widget.onOpenChars,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    child: Center(
                      child: Container(
                        width: 34,
                        height: 34,
                decoration: BoxDecoration(
                  color: t.card,
                  shape: BoxShape.circle,
                  border: Border.all(color: t.bd),
                ),
                child: ClipOval(
                  child: Image.asset(
                    charAsset(ref.watch(focusProvider.select((f) => f.character))),
                    cacheWidth: 160,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Icon(Icons.favorite, color: t.ac, size: 18),
                  ),
                ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ] else ...[
            // Kun jadvali (Timeline) tahrirlash.
            _LabeledAction(
              tooltip: StringsUz.titleTimeline,
              label: 'Jadval',
              onTap: () => notifier.openApp(MiniApp.acts),
              icon: TimelineGlyph(color: t.tx, size: 24),
            ),
            // Oylik kalendar (milodiy + hijriy, kunlik vazifalar).
            _LabeledAction(
              tooltip: StringsUz.titleCalendar,
              label: 'Kalendar',
              onTap: () => notifier.openApp(MiniApp.calendar),
              icon: Icon(Icons.calendar_today_outlined, color: t.tx, size: 22),
            ),
          ],
        ],
      ),
    );
  }
}

/// Ostida qisqa yozuvi bor yuqori panel tugmasi.
class _LabeledAction extends StatelessWidget {
  final String tooltip, label;
  final Widget icon;
  final VoidCallback onTap;
  const _LabeledAction({required this.tooltip, required this.label, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          width: 56,
          height: 48,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(height: 28, child: Center(child: icon)),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label,
                  style: TextStyle(color: context.tokens.tx, fontSize: 11, fontWeight: FontWeight.w600)),
            ),
          ]),
        ),
      ),
    );
  }
}
