import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/router.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';

class AppsScreen extends ConsumerWidget {
  const AppsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final notifier = ref.read(navProvider.notifier);
    final native = ref.read(nativeChannelProvider);

    final items = <_AppTileData>[
      _AppTileData('Iymon', Icons.favorite_border_rounded, () => notifier.openApp(MiniApp.iymon)),
      _AppTileData('Islom', Icons.mosque_outlined, () => notifier.openApp(MiniApp.islom)),
      _AppTileData('Ehson', Icons.volunteer_activism_outlined, () => notifier.openApp(MiniApp.ehson)),
      _AppTileData('Qur’on', Icons.menu_book_rounded, () => notifier.openApp(MiniApp.quron)),
      _AppTileData('Sunnat', Icons.auto_stories_outlined, () => notifier.openApp(MiniApp.sunnat)),
      _AppTileData(StringsUz.titleMutolaa, Icons.library_books_outlined, () => notifier.openApp(MiniApp.lib)),
      _AppTileData(StringsUz.titleDaloil, Icons.book_outlined, () => notifier.openApp(MiniApp.mut)),
      _AppTileData('Tazkiyatun nafs', Icons.spa_outlined, () => notifier.openApp(MiniApp.tazkiyatun)),
      _AppTileData('Mujoohadat ush-Shaytoon', Icons.shield_outlined, () => notifier.openApp(MiniApp.mujoohadat)),
      _AppTileData(StringsUz.titleZikr, Icons.flare_rounded, () => notifier.openApp(MiniApp.zikr)),
      _AppTileData(StringsUz.titleCalculator, Icons.calculate_outlined, () => notifier.openApp(MiniApp.calculator)),
      _AppTileData(StringsUz.titleTables, Icons.table_chart_outlined, () => notifier.openApp(MiniApp.tables)),
      _AppTileData(StringsUz.titleDates, Icons.event_outlined, () => notifier.openApp(MiniApp.dates)),
      _AppTileData(StringsUz.titleActs, Icons.calendar_today_outlined, () => notifier.openApp(MiniApp.acts)),
      _AppTileData(StringsUz.titleNotes, Icons.note_alt_outlined, () => notifier.openApp(MiniApp.notes)),
      _AppTileData(StringsUz.titleExport, Icons.download_outlined, () => notifier.openApp(MiniApp.exportData)),
      _AppTileData(
        'Tibbul qulub',
        Icons.public_rounded,
        () => native.openSite('https://abdulhaygulomjonov.github.io/Tibbul-qulub/'),
      ),
      _AppTileData(
        'Ibn Sino Academy',
        Icons.school_outlined,
        () => native.openSite('https://abdulhaygulomjonov.github.io/ibn-sina-academy/'),
      ),
      _AppTileData(
        'Telegram',
        Icons.send_rounded,
        () => launchUrl(Uri.parse('https://t.me/Muslimlifestyle_app'), mode: LaunchMode.externalApplication),
      ),
    ];

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.95,
      ),
      itemCount: items.length,
      itemBuilder: (_, idx) {
        final item = items[idx];
        return GestureDetector(
          onTap: item.onTap,
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: t.bd),
              boxShadow: t.cardShadow,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: t.wsel,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(item.icon, color: t.ac, size: 22),
                ),
                const SizedBox(height: 8),
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: t.tx,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AppTileData {
  final String title;
  final IconData icon;
  final VoidCallback onTap;
  const _AppTileData(this.title, this.icon, this.onTap);
}
