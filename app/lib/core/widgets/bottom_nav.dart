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
    const items = <(MainTab, NavGlyph?, String?, String)>[
      (MainTab.home, NavGlyph.home, null, StringsUz.tabHome),
      (MainTab.tasks, NavGlyph.tasks, null, StringsUz.tabTasks),
      (MainTab.focus, NavGlyph.garden, null, StringsUz.tabFocus),
      (MainTab.stats, NavGlyph.stats, null, StringsUz.tabStats),
      (MainTab.f40, null, null, StringsUz.tabF40),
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
                      gradient: (selected && item.$1 != MainTab.focus)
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
                      boxShadow: (selected && item.$1 != MainTab.focus)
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
                        if (item.$2 == null)
                          SizedBox(
                            width: 28,
                            height: 28,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Ichki yumshoq "qalin" hoshiya
                                Container(
                                  margin: const EdgeInsets.all(1.9),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(6.6),
                                    border: Border.all(color: fg.withValues(alpha: 0.28), width: 2.6),
                                  ),
                                ),
                                Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8.5),
                                    border: Border.all(color: fg, width: 1.9),
                                  ),
                                ),
                                Text(
                                  '40',
                                  style: TextStyle(
                                    color: fg,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    height: 1.1,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (item.$1 == MainTab.focus)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            width: selected ? 46 : 34,
                            height: selected ? 46 : 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFB79CED).withValues(alpha: selected ? 0.60 : 0.30),
                                  blurRadius: selected ? 12 : 7,
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: Image.asset(
                                'assets/img/nav_bog.webp',
                                fit: BoxFit.cover,
                                filterQuality: FilterQuality.medium,
                              ),
                            ),
                          )
                        else
                          NavIcon(item.$2!, selected: selected, color: fg, size: 38),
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
