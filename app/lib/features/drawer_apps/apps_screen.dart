import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_ui.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/router.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';

class AppsScreen extends ConsumerWidget {
  const AppsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final native = ref.read(nativeChannelProvider);
    final nav = ref.read(navProvider.notifier);

    final items = <_AppTileData>[
      _AppTileData(
        StringsUz.titleActs,
        Icons.schedule_outlined,
        () => nav.openApp(MiniApp.acts),
      ),
      _AppTileData(
        StringsUz.titleDaloil,
        Icons.menu_book_outlined,
        () => nav.openApp(MiniApp.mut),
      ),
      _AppTileData(
        StringsUz.titleTables,
        Icons.table_chart_outlined,
        () => nav.openApp(MiniApp.tables),
      ),
      _AppTileData(
        UiStr.sZikrHisoblagich,
        Icons.auto_awesome_outlined,
        () => nav.openApp(MiniApp.zikr),
      ),
      _AppTileData(
        StringsUz.titleCalendar,
        Icons.calendar_today_outlined,
        () => nav.openApp(MiniApp.calendar),
      ),
      _AppTileData(
        StringsUz.titleDates,
        Icons.event_note_outlined,
        () => nav.openApp(MiniApp.dates),
      ),
      _AppTileData(
        StringsUz.titleNotes,
        Icons.sticky_note_2_outlined,
        () => nav.openApp(MiniApp.notes),
      ),
      _AppTileData(
        StringsUz.titleCalculator,
        Icons.calculate_outlined,
        () => nav.openApp(MiniApp.calculator),
      ),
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
    ];

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.85,
      ),
      itemCount: items.length,
      itemBuilder: (_, idx) {
        final item = items[idx];
        return Semantics(
          button: true,
          label: item.title,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: item.onTap,
            child: Container(
              padding: const EdgeInsets.all(8),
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
                  const SizedBox(height: 6),
                  Flexible(
                    child: Text(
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
                  ),
                ],
              ),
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
