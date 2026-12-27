import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/router.dart';
import '../../app/theme/app_tokens.dart';
import 'nav_icons.dart';

class AppBottomNav extends ConsumerWidget {
  const AppBottomNav({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final current = ref.watch(navProvider.select((s) => s.tab));
    final notifier = ref.read(navProvider.notifier);

    // (tab, ikonka, ko'rinadigan yozuv, ekran o'qigichlar uchun nom)
    // Hamma tugmada faqat ikonka. Bog' tugmasi — to'liq yumaloq rasm, tanlanganda fon "tabletka"siz kattalashadi.
    const items = <(MainTab, NavGlyph, String?, String)>[
      (MainTab.home, NavGlyph.home, null, StringsUz.tabHome),
      (MainTab.tasks, NavGlyph.tasks, null, StringsUz.tabTasks),
      (MainTab.focus, NavGlyph.garden, null, StringsUz.tabFocus),
      (MainTab.stats, NavGlyph.stats, null, StringsUz.tabStats),
      (MainTab.profile, NavGlyph.profile, null, StringsUz.tabProfile),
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
            final onGold = Theme.of(context).brightness == Brightness.dark ? t.bg : t.tx;
            final fg = selected ? onGold : t.ac;
            final label = item.$3;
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
                    height: 54,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: (selected && item.$1 != MainTab.focus) ? t.hi : null,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: (selected && item.$1 != MainTab.focus)
                          ? [
                              BoxShadow(
                                color: t.hi.withValues(alpha: 0.45),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (item.$1 == MainTab.focus)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            width: selected ? 46 : 34,
                            height: selected ? 46 : 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: t.hi.withValues(alpha: selected ? 0.60 : 0.30),
                                  blurRadius: selected ? 12 : 7,
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: Image.asset(
                                'assets/img/nav_bog.webp',
                                cacheWidth: 160,
                                fit: BoxFit.cover,
                                filterQuality: FilterQuality.medium,
                              ),
                            ),
                          )
                        else
                          NavIcon(item.$2, selected: selected, color: fg, size: 38),
                        if (label != null) ...[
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
                                fontSize: 11.5,
                                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                                letterSpacing: 0.1,
                              ),
                            ),
                          ),
                        ],
                      ],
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
