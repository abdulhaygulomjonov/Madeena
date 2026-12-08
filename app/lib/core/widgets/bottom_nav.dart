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

    const items = [
      (MainTab.home, Icons.home_outlined, StringsUz.tabHome),
      (MainTab.tasks, Icons.check_circle_outline_rounded, StringsUz.tabTasks),
      (MainTab.focus, Icons.timer_outlined, StringsUz.tabFocus),
      (MainTab.stats, Icons.pie_chart_outline_rounded, StringsUz.tabStats),
      (MainTab.f40, Icons.looks_4_outlined, StringsUz.tabF40),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: BoxDecoration(
          color: t.card.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: t.bd),
          boxShadow: t.cardShadow,
        ),
        child: Row(
          children: items.map((item) {
            final selected = current == item.$1;
            return Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => notifier.showTab(item.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  decoration: BoxDecoration(
                    color: selected ? t.ac : Colors.transparent,
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (item.$1 == MainTab.f40)
                        Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: selected ? t.onAc : t.mu,
                              width: 1.8,
                            ),
                          ),
                          child: Text(
                            '40',
                            style: TextStyle(
                              color: selected ? t.onAc : t.mu,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      else
                        Icon(
                          item.$2,
                          size: 22,
                          color: selected ? t.onAc : t.mu,
                        ),
                      const SizedBox(height: 3),
                      Text(
                        item.$3,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: selected ? t.onAc : t.mu,
                          fontSize: 10.5,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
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
