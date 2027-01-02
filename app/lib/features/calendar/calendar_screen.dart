import '../../core/models/date_item.dart';
import '../../core/widgets/tappable.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/storage/unified_store.dart';
import '../../core/utils/hijri_date.dart';
import '../../core/widgets/modal_sheet.dart';
import '../home/home_screen.dart';
import '../timeline_editor/task_sheet.dart';
import '../../app/l10n/strings_ui.dart';
part 'calendar_grid_parts.dart';

/// Kalendar: tepada hijriy oy, pastda milodiy oy — ikkalasi bitta ekranga sig'adi.
/// Bir kalendarda kun tanlansa, ikkinchisi ham o'sha kunga o'tadi.
/// Pastdagi qatorda tanlangan kun va uning vazifalari (Timeline bilan bir manba).
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

const _gMonths = [
  'Yanvar', 'Fevral', 'Mart', 'Aprel', 'May', 'Iyun',
  'Iyul', 'Avgust', 'Sentabr', 'Oktabr', 'Noyabr', 'Dekabr',
];
const _wd = ['Du', 'Se', 'Ch', 'Pa', 'Ju', 'Sh', 'Ya'];
const _wdFull = ['Dushanba', 'Seshanba', 'Chorshanba', 'Payshanba', 'Juma', 'Shanba', 'Yakshanba'];

bool _same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late int _hy, _hm; // ko'rsatilayotgan hijriy oy
  late DateTime _gm; // ko'rsatilayotgan milodiy oy (1-kun)
  late DateTime _sel;
  Set<String> _important = {}; // "Muhim sanalar"da kiritilgan kunlar (yyyy-mm-dd)
  StreamSubscription<void>? _sub;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _select(DateTime(n.year, n.month, n.day));
    _loadImportant();
    _sub = ref.read(unifiedStoreProvider).changes.listen((_) => _loadImportant());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _loadImportant() async {
    final store = ref.read(unifiedStoreProvider);
    await store.ensureLoaded();
    final set = <String>{
      for (final item in DateItem.listFrom(store.getData('dates')))
        if (item.calendarKey != null) item.calendarKey!,
    };
    if (!mounted) return;
    setState(() => _important = set);
  }

  /// Kunni tanlaydi va ikkala kalendarni shu kun turgan oyga o'tkazadi.
  void _select(DateTime d) {
    _sel = d;
    final h = HijriDate.fromGregorian(d);
    _hy = h.year;
    _hm = h.month;
    _gm = DateTime(d.year, d.month);
  }

  void _shiftH(int k) => setState(() {
        var m = _hm + k, y = _hy;
        if (m < 1) {
          m = 12;
          y--;
        } else if (m > 12) {
          m = 1;
          y++;
        }
        _hy = y;
        _hm = m;
      });

  void _shiftG(int k) => setState(() => _gm = DateTime(_gm.year, _gm.month + k));

  /// Nuqta faqat "Muhim sanalar"da kiritilgan kunlarda chiqadi (oddiy vazifalar uchun emas).
  bool _marked(DateTime d) => _important.contains('${d.year}-${d.month}-${d.day}');

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(homeTimelineProvider).where((e) => !e.isPrayer).toList();
    final today = DateTime.now();

    // Hijriy oy kunlari (milodiy sanalar ro'yxati).
    final hStart = HijriDate.monthStart(_hy, _hm);
    final hLen = HijriDate.monthLength(_hy, _hm);
    final hDays = [for (var i = 0; i < hLen; i++) DateTime(hStart.year, hStart.month, hStart.day + i)];

    // Milodiy oy kunlari.
    final gLen = DateTime(_gm.year, _gm.month + 1, 0).day;
    final gDays = [for (var i = 1; i <= gLen; i++) DateTime(_gm.year, _gm.month, i)];

    final dayTasks = items.where((e) => e.runsOn(_sel)).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Column(
        children: [
          Expanded(
            child: _MonthGrid(
              title: HijriDate.monthName(_hm).toUpperCase(),
              year: '$_hy',
              days: hDays,
              labelOf: (i, _) => '${i + 1}',
              sel: _sel,
              today: today,
              marked: _marked,
              onPrev: () => _shiftH(-1),
              onNext: () => _shiftH(1),
              onTap: (d) => setState(() => _select(d)),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _MonthGrid(
              title: _gMonths[_gm.month - 1].toUpperCase(),
              year: '${_gm.year}',
              days: gDays,
              labelOf: (_, d) => '${d.day}',
              sel: _sel,
              today: today,
              marked: _marked,
              onPrev: () => _shiftG(-1),
              onNext: () => _shiftG(1),
              onTap: (d) => setState(() => _select(d)),
            ),
          ),
          const SizedBox(height: 10),
          _DayBar(
            day: _sel,
            today: today,
            count: dayTasks.length,
            onOpen: () => _openDay(_sel),
            onAdd: _sel.isBefore(DateTime(today.year, today.month, today.day))
                ? null
                : () => showTaskSheet(context, ref, defaultOnce: true, onceDate: TimelineItem.isoDay(_sel)),
          ),
        ],
      ),
    );
  }

  /// Tanlangan kunning vazifalari.
  void _openDay(DateTime d) {
    final now = DateTime.now();
    final isToday = _same(d, now);
    showAppModal(
      context: context,
      title: _dayTitle(d, now),
      flexChild: true,
      child: Consumer(
        builder: (ctx, ref, _) {
          final t = ctx.tokens;
          final list = ref.watch(homeTimelineProvider).where((e) => !e.isPrayer && e.runsOn(d)).toList();
          if (list.isEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text(UiStr.sBuKundaVazifaYoq, style: TextStyle(color: t.mu))),
            );
          }
          return ListView(
            shrinkWrap: true,
            children: [
              for (final it in list)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: t.bg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: t.bd),
                  ),
                  child: ListTile(
                    onTap: () => showTaskSheet(ctx, ref, edit: it),
                    // Bajarildi belgisi faqat bugun uchun (Timeline ham shunday).
                    leading: isToday
                        ? IconButton(
                            tooltip: it.done ? UiStr.a11yBekor : UiStr.a11yBajarildi,
                            icon: Icon(
                              it.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                              color: it.done ? t.ac : t.mu,
                            ),
                            onPressed: () => ref.read(homeTimelineProvider.notifier).toggle(it.id),
                          )
                        : Icon(Icons.circle, size: 10, color: t.ac),
                    title: Text(
                      it.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isToday && it.done ? t.mu : t.tx,
                        fontWeight: FontWeight.w700,
                        decoration: isToday && it.done ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    subtitle: Text(
                      [
                        for (final s in kPrayerSections)
                          if (s.$1 == it.section) s.$2,
                        if (taskMeta(it).isNotEmpty) taskMeta(it),
                      ].join(' · '),
                      style: TextStyle(color: t.mu, fontSize: 12.5),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

String _dayTitle(DateTime d, DateTime now) {
  final g = '${d.day} ${_gMonths[d.month - 1].toLowerCase()}';
  return _same(d, now) ? 'Bugun, $g' : '${_wdFull[d.weekday - 1]}, $g';
}

/// Bitta oy jadvali: sarlavha (‹ OY NOMI  yil ›), hafta kunlari va kunlar.
/// Qatorlar mavjud balandlikka teng bo'linadi — ekranga to'liq sig'adi.
