import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/router.dart';
import '../../app/theme/app_tokens.dart';

class AppBottomNav extends ConsumerWidget {
  const AppBottomNav({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mode = dark ? 'dark' : 'light';
    final current = ref.watch(navProvider.select((s) => s.tab));
    final notifier = ref.read(navProvider.notifier);

    // (tab, ikonka fayl nomi, ko'rinadigan yozuv, ekran o'qigichlar uchun nom)
    const items = <(MainTab, String, String, String)>[
      (MainTab.home, 'home', StringsUz.tabHome, StringsUz.tabHome),
      (MainTab.tasks, 'tasks', StringsUz.tabTasks, StringsUz.tabTasks),
      (MainTab.focus, 'focus', StringsUz.tabFocus, StringsUz.tabFocus),
      (MainTab.stats, 'stats', StringsUz.tabStats, StringsUz.tabStats),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: BoxDecoration(
          color: t.card.withValues(alpha: 0.97),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: t.ac.withValues(alpha: 0.22)),
          boxShadow: [
            ...t.cardShadow,
            BoxShadow(
              color: t.ac.withValues(alpha: 0.10),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: items.map((item) {
            final selected = current == item.$1;
            final fg = selected ? (dark ? t.hi : t.tx) : t.ac;
            final label = item.$3;
            final iconPath = 'assets/img/nav_${item.$2}_$mode.png';
            return Expanded(
              child: Semantics(
                button: true,
                selected: selected,
                label: item.$4,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => notifier.showTab(item.$1),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    height: 62,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? t.hi.withValues(alpha: dark ? 0.20 : 0.22) : null,
                      borderRadius: BorderRadius.circular(16),
                      border: selected
                          ? Border.all(color: t.hi.withValues(alpha: 0.58), width: 1.5)
                          : null,
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: t.hi.withValues(alpha: dark ? 0.22 : 0.26),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedScale(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            scale: selected ? 1.08 : 0.96,
                            child: Opacity(
                              opacity: selected ? 1.0 : 0.84,
                              child: Image.asset(
                                iconPath,
                                width: 30,
                                height: 30,
                                cacheWidth: 160,
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.medium,
                                gaplessPlayback: true,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              label,
                              maxLines: 1,
                              softWrap: false,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: fg,
                                fontSize: 12,
                                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                                letterSpacing: 0.1,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}
