import '../../core/utils/hijri_date.dart';
import '../../core/utils/prayer_times.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/app_db.dart';

class TimelineItem {
  final String id;
  final String section; // 'before_fajr' | 'fajr' | 'dhuhr' | 'asr' | 'maghrib' | 'isha' | 'after_isha'
  final String title;
  final String subtitle;
  final bool isPrayer;
  final bool done;

  const TimelineItem({
    required this.id,
    required this.section,
    required this.title,
    this.subtitle = '',
    this.isPrayer = false,
    this.done = false,
  });

  TimelineItem copyWith({bool? done}) => TimelineItem(
        id: id,
        section: section,
        title: title,
        subtitle: subtitle,
        isPrayer: isPrayer,
        done: done ?? this.done,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'sec': section,
        't': title,
        'u': subtitle,
        'pr': isPrayer ? 1 : 0,
        'x': done ? 1 : 0,
      };

  factory TimelineItem.fromJson(Map<String, dynamic> j) => TimelineItem(
        id: j['id']?.toString() ?? '',
        section: j['sec']?.toString() ?? 'before_fajr',
        title: j['t']?.toString() ?? '',
        subtitle: j['u']?.toString() ?? '',
        isPrayer: j['pr'] == 1,
        done: j['x'] == 1,
      );
}

/// Authoritative prayer-time timeline order (from `block-07.js`):
/// 1. Bomdoddan avval (no header/button)
/// 2. Bomdod -> 3. Peshin -> 4. Asr -> 5. Shom -> 6. Xufton
/// 7. Xuftondan so'ng
const List<(String, String)> kPrayerSections = [
  ('before_fajr', StringsUz.secBeforeFajr),
  ('fajr', StringsUz.secFajr),
  ('dhuhr', StringsUz.secDhuhr),
  ('asr', StringsUz.secAsr),
  ('maghrib', StringsUz.secMaghrib),
  ('isha', StringsUz.secIsha),
  ('after_isha', StringsUz.secAfterIsha),
];

class HomeTimelineNotifier extends StateNotifier<List<TimelineItem>> {
  final AppDb _db;
  final NativeChannel _native;

  HomeTimelineNotifier(this._db, this._native) : super([]) {
    _load();
  }

  Future<void> _load() async {
    final raw = await _db.getBlob('home_timeline');
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = (jsonDecode(raw) as List)
            .map((e) => TimelineItem.fromJson(e as Map<String, dynamic>))
            .toList();
        state = list;
        return;
      } catch (_) {}
    }
    final pt = PrayerTimesCalculator.calculate(DateTime.now());
    state = [
      TimelineItem(id: 'p_fajr', section: 'fajr', title: 'Bomdod namozi', subtitle: pt.fajr, isPrayer: true),
      TimelineItem(id: 'p_dhuhr', section: 'dhuhr', title: 'Peshin namozi', subtitle: pt.dhuhr, isPrayer: true),
      TimelineItem(id: 'p_asr', section: 'asr', title: 'Asr namozi', subtitle: pt.asr, isPrayer: true),
      TimelineItem(id: 'p_maghrib', section: 'maghrib', title: 'Shom namozi', subtitle: pt.maghrib, isPrayer: true),
      TimelineItem(id: 'p_isha', section: 'isha', title: 'Xufton namozi', subtitle: pt.isha, isPrayer: true),
    ];
  }

  Future<void> toggle(String id) async {
    state = [
      for (final item in state)
        if (item.id == id) item.copyWith(done: !item.done) else item,
    ];
    await _db.putBlob('home_timeline', jsonEncode(state.map((e) => e.toJson()).toList()));
    await _syncNativeWidget();
  }

  Future<void> _syncNativeWidget() async {
    final now = DateTime.now();
    final today =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final rows = <Map<String, dynamic>>[];
    for (final sec in kPrayerSections) {
      final items = state.where((i) => i.section == sec.$1).toList();
      if (items.isEmpty) continue;
      if (sec.$1 != 'before_fajr') {
        rows.add({'ty': 's', 't': sec.$2, 'u': '', 'k': '', 'x': 0});
      }
      for (final it in items) {
        rows.add({
          'ty': 't',
          't': it.title,
          'u': it.subtitle,
          'k': it.id,
          'x': it.done ? 1 : 0,
        });
      }
    }
    await _native.tlSync(jsonEncode({'d': today, 'rows': rows}));
  }
}

final homeTimelineProvider =
    StateNotifierProvider<HomeTimelineNotifier, List<TimelineItem>>((ref) {
  return HomeTimelineNotifier(ref.watch(appDbProvider), ref.watch(nativeChannelProvider));
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final items = ref.watch(homeTimelineProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 4),
          child: Text(
            HijriDate.fromGregorian(DateTime.now()).formatUz(),
            style: TextStyle(color: t.mu, fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ),
        _HadithCard(tokens: t),
        const SizedBox(height: 16),
        ..._buildOrderedSections(context, ref, items),
      ],
    );
  }

  List<Widget> _buildOrderedSections(
    BuildContext context,
    WidgetRef ref,
    List<TimelineItem> items,
  ) {
    final t = context.tokens;
    final widgets = <Widget>[];
    for (final sec in kPrayerSections) {
      final secItems = items.where((i) => i.section == sec.$1).toList();
      if (secItems.isEmpty) continue;
      // "Bomdoddan avval" has no header/button per spec.
      if (sec.$1 != 'before_fajr') {
        widgets.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
            child: Text(
              sec.$2,
              style: TextStyle(
                color: t.mu,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
          ),
        );
      }
      for (final it in secItems) {
        widgets.add(
          RepaintBoundary(
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: t.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: t.bd),
                boxShadow: t.cardShadow,
              ),
              child: ListTile(
                onTap: () => ref.read(homeTimelineProvider.notifier).toggle(it.id),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                title: Text(
                  it.title,
                  style: TextStyle(
                    color: it.done ? t.mu : t.tx,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    decoration: it.done ? TextDecoration.lineThrough : null,
                  ),
                ),
                subtitle: it.subtitle.isEmpty
                    ? null
                    : Text(
                        it.subtitle,
                        style: TextStyle(color: t.mu, fontSize: 12.5),
                      ),
                trailing: Icon(
                  it.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  color: it.done ? t.ac : t.mu,
                  size: 26,
                ),
              ),
            ),
          ),
        );
      }
    }
    return widgets;
  }
}

class _HadithCard extends StatelessWidget {
  final AppTokens tokens;
  const _HadithCard({required this.tokens});

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(t.radius),
        border: Border.all(color: t.ac.withValues(alpha: 0.45)),
        boxShadow: t.cardShadow,
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(t.radius - 5),
          border: Border.all(color: t.ac.withValues(alpha: 0.35)),
        ),
        child: Stack(
          children: [
            Positioned(top: 0, left: 0, child: _CornerMark(color: t.ac)),
            Positioned(top: 0, right: 0, child: Transform.flip(flipX: true, child: _CornerMark(color: t.ac))),
            Positioned(bottom: 0, left: 0, child: Transform.flip(flipY: true, child: _CornerMark(color: t.ac))),
            Positioned(
              bottom: 0,
              right: 0,
              child: Transform.flip(flipX: true, flipY: true, child: _CornerMark(color: t.ac)),
            ),
            Column(
              children: [
                const SizedBox(height: 6),
                Text(
                  StringsUz.homeHadithAr,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: 'AmiriQuran',
                    color: t.ac,
                    fontSize: 20,
                    height: 1.75,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: Divider(color: t.bd, thickness: 1)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Transform.rotate(
                        angle: 0.785398,
                        child: Container(
                          width: 7,
                          height: 7,
                          color: t.gold,
                        ),
                      ),
                    ),
                    Expanded(child: Divider(color: t.bd, thickness: 1)),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  StringsUz.homeHadithUz,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: t.tx,
                    fontSize: 13.5,
                    height: 1.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  StringsUz.homeHadithSrc,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: t.gold,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CornerMark extends StatelessWidget {
  final Color color;
  const _CornerMark({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: color, width: 1.6),
          left: BorderSide(color: color, width: 1.6),
        ),
      ),
    );
  }
}
