import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/router.dart';
import '../../app/theme/app_tokens.dart';
import '../../app/l10n/strings_ui.dart';
import '../../core/widgets/madeena_icons.dart';

/// Side navigation drawer matching `06_drawer.png` (`dw`).
class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final notifier = ref.read(navProvider.notifier);

    return Material(
      color: Colors.transparent,
      child: Row(
        children: [
          Container(
            width: 286,
            height: double.infinity,
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(26)),
              border: Border(right: BorderSide(color: t.bd)),
              boxShadow: t.cardShadow,
            ),
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 16, 14),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: t.ac,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          StringsUz.appName,
                          style: TextStyle(
                            color: t.tx,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      children: [
                        _SectionLabel(text: 'BO’LIMLAR', color: t.mu),
                        _DrawerTile(
                          glyph: MadeenaGlyph.daloil,
                          label: StringsUz.titleDaloil,
                          onTap: () => notifier.openApp(MiniApp.mut),
                        ),
                        _DrawerTile(
                          glyph: MadeenaGlyph.tables,
                          label: StringsUz.titleTables,
                          onTap: () => notifier.openApp(MiniApp.tables),
                        ),
                        _DrawerTile(
                          glyph: MadeenaGlyph.today,
                          label: StringsUz.titleActs,
                          onTap: () => notifier.openApp(MiniApp.acts),
                        ),
                        _DrawerTile(
                          glyph: MadeenaGlyph.apps,
                          label: StringsUz.titleApps,
                          onTap: () => notifier.showTab(MainTab.apps),
                        ),
                        const SizedBox(height: 12),
                        _SectionLabel(text: 'VOSITALAR', color: t.mu),
                        _DrawerTile(
                          glyph: MadeenaGlyph.notifications,
                          label: UiStr.sBildirishnomalar,
                          onTap: () => notifier.showTab(MainTab.settings),
                        ),
                        _DrawerTile(
                          glyph: MadeenaGlyph.zikr,
                          label: UiStr.sZikrHisoblagich,
                          onTap: () => notifier.openApp(MiniApp.zikr),
                        ),
                        _DrawerTile(
                          glyph: MadeenaGlyph.dates,
                          label: StringsUz.titleDates,
                          onTap: () => notifier.openApp(MiniApp.dates),
                        ),
                        _DrawerTile(
                          glyph: MadeenaGlyph.calculator,
                          label: UiStr.sKalkulyator,
                          onTap: () => notifier.openApp(MiniApp.calculator),
                        ),
                        _DrawerTile(
                          glyph: MadeenaGlyph.notes,
                          label: StringsUz.titleNotes,
                          onTap: () => notifier.openApp(MiniApp.notes),
                        ),
                        _DrawerTile(
                          glyph: MadeenaGlyph.settings,
                          label: StringsUz.titleSettings,
                          onTap: () => notifier.showTab(MainTab.settings),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 18, 16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: InkWell(
                        onTap: () => launchUrl(
                          Uri.parse('https://t.me/Medcoders'),
                          mode: LaunchMode.externalApplication,
                        ),
                        customBorder: const CircleBorder(),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Image.asset(
                            'assets/img/embedded-a0c6a4bf15ad.png',
                            width: 32,
                            height: 32,
                            cacheWidth: 96,
                            semanticLabel: 'Telegram',
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Semantics(
              button: true,
              label: UiStr.sYopish,
              child: GestureDetector(
                onTap: () => notifier.setDrawer(false),
                child: Container(color: Colors.black38),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  final Color color;
  const _SectionLabel({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.0,
        ),
      ),
    );
  }
}

class _DrawerTile extends StatelessWidget {
  final MadeenaGlyph glyph;
  final String label;
  final VoidCallback onTap;

  const _DrawerTile({
    required this.glyph,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: t.wsel,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: MadeenaIcon(glyph, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: t.tx,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
