import '../../app/theme/app_colors.dart';
import '../../core/app_log.dart';
import '../../core/utils/hijri_date.dart';
import '../../core/utils/prayer_times.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/app_db.dart';
import '../../core/storage/prefs_store.dart';
import '../library/content_service.dart';
import '../notifications/notif_service.dart';
import '../../app/l10n/strings_ui.dart';
import '../../app/router.dart';
import 'timeline_item.dart';
import '../../core/widgets/madeena_icons.dart';

export 'timeline_item.dart';

part 'home_widgets.dart';
part 'home_timeline_notifier.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  List<HadithItem> _hadiths = const [];
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _hadiths = ref.read(contentServiceProvider).getCachedHadiths();
    unawaited(_syncHadiths());
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  Future<void> _syncHadiths() async {
    try {
      final list = await ref.read(contentServiceProvider).syncHadiths();
      if (!mounted) return;
      setState(() => _hadiths = list);
    } catch (e, st) {
      AppLog.error(e, st, 'home_screen');
    }
  }

  HadithItem _todayHadith() {
    if (_hadiths.isEmpty) {
      return const HadithItem(
        id: 'default',
        arabic: StringsUz.homeHadithAr,
        translation: StringsUz.homeHadithUz,
        source: StringsUz.homeHadithSrc,
        order: 0,
        published: true,
      );
    }
    final dayOfYear = _now.difference(DateTime(_now.year, 1, 1)).inDays;
    return _hadiths[dayOfYear % _hadiths.length];
  }

  static const _uzMonths = [
    'yanvar', 'fevral', 'mart', 'aprel', 'may', 'iyun',
    'iyul', 'avgust', 'sentabr', 'oktabr', 'noyabr', 'dekabr',
  ];

  String _gregorianShort(DateTime d) => '${d.day}-${_uzMonths[d.month - 1]}';

  (String name, String time, String left) _nextPrayer(DateTime now) {
    final list = PrayerTimesCalculator.calculate(now).toLiveList();
    final curMin = now.hour * 60 + now.minute;
    int parseMin(String hhmm) {
      final parts = hhmm.split(':');
      if (parts.length != 2) return 0;
      return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
    }

    for (final item in list) {
      final tStr = item['t'] ?? '00:00';
      final pMin = parseMin(tStr);
      if (pMin > curMin) {
        final diff = pMin - curMin;
        final h = (diff ~/ 60).toString().padLeft(2, '0');
        final m = (diff % 60).toString().padLeft(2, '0');
        return (item['n'] ?? '', tStr, '$h:$m qoldi');
      }
    }
    // Ertangi Bomdod
    final first = list.first;
    final tStr = first['t'] ?? '05:00';
    final diff = (24 * 60 - curMin) + parseMin(tStr);
    final h = (diff ~/ 60).toString().padLeft(2, '0');
    final m = (diff % 60).toString().padLeft(2, '0');
    return (first['n'] ?? 'Bomdod', tStr, '$h:$m qoldi');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hadith = _todayHadith();
    final dateText = '${HijriDate.fromGregorian(_now).formatUz()}  •  ${_gregorianShort(_now)}';
    final next = _nextPrayer(_now);
    final notifier = ref.read(navProvider.notifier);

    return Stack(
      children: [
        // Nozik Madina arkasi silueti
        Positioned(
          top: -8,
          left: 0,
          right: 0,
          height: 180,
          child: IgnorePointer(
            child: CustomPaint(
              painter: _MadinahArchPainter(
                (dark ? t.gold : t.ac).withValues(alpha: dark ? 0.08 : 0.06),
              ),
            ),
          ),
        ),
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 108),
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: t.card.withValues(alpha: dark ? 0.85 : 0.94),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: t.bd),
                ),
                child: Text(
                  dateText,
                  style: TextStyle(
                    color: dark ? t.mu : t.tx,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _HadithCard(tokens: t, hadith: hadith),
            const SizedBox(height: 12),
            _NextPrayerCard(
              name: next.$1,
              time: next.$2,
              countdown: next.$3,
              onTap: () => notifier.openApp(MiniApp.acts),
            ),
            const SizedBox(height: 14),
            _QuickActionsRow(
              onDaloil: () => notifier.openApp(MiniApp.mut),
              onZikr: () => notifier.openApp(MiniApp.zikr),
              onDates: () => notifier.openApp(MiniApp.dates),
              onTables: () => notifier.openApp(MiniApp.tables),
            ),
          ],
        ),
      ],
    );
  }
}
