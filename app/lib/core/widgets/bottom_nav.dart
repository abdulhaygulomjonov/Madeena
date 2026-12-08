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
    final current = ref.watch(navProvider.select((s) => s.tab));
    final notifier = ref.read(navProvider.notifier);

    // (tab, oddiy ikonka, tanlangan ikonka, nom)
    const items = [
      (MainTab.home, Icons.home_outlined, Icons.home_rounded, StringsUz.tabHome),
      (MainTab.tasks, Icons.check_circle_outline_rounded, Icons.check_circle_rounded, StringsUz.tabTasks),
      (MainTab.focus, Icons.timer_outlined, Icons.timer_rounded, StringsUz.tabFocus),
      (MainTab.stats, Icons.pie_chart_outline_rounded, Icons.pie_chart_rounded, StringsUz.tabStats),
      (MainTab.f40, Icons.looks_4_outlined, Icons.looks_4_outlined, StringsUz.tabF40),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        decoration: BoxDecoration(
          color: t.card.withValues(alpha: 0.97),
          borderRadius: BorderRadius.circular(34),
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
            final fg = selected ? t.onAc : t.mu;
            return Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => notifier.showTab(item.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 3),
                  decoration: BoxDecoration(
                    gradient: selected
                        ? LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color.lerp(t.ac, Colors.white, 0.10)!,
                              Color.lerp(t.ac, Colors.black, 0.16)!,
                            ],
                          )
                        : null,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: t.ac.withValues(alpha: 0.38),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (item.$1 == MainTab.f40)
                        Container(
                          width: 26,
                          height: 26,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(7.5),
                            border: Border.all(color: fg, width: 2),
                          ),
                          child: Text(
                            '40',
                            style: TextStyle(
                              color: fg,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                            ),
                          ),
                        )
                      else
                        Icon(
                          selected ? item.$3 : item.$2,
                          size: 26,
                          color: fg,
                        ),
                      const SizedBox(height: 4),
                      // Nom hech qachon kesilmaydi: joy yetmasa biroz kichrayadi
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          item.$4,
                          maxLines: 1,
                          softWrap: false,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: fg,
                            fontSize: 11.5,
                            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ),
                    ],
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
