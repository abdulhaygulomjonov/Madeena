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
    final raw = (store.getData('dates') as List?) ?? const [];
    final set = <String>{};
    for (final r in raw) {
      if (r is Map && r['d'] != null) {
        final p = '${r['d']}'.split('-');
        if (p.length == 3) {
          final y = int.tryParse(p[0]), m = int.tryParse(p[1]), d = int.tryParse(p[2]);
          if (y != null && m != null && d != null) set.add('$y-$m-$d');
        }
      }
    }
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
class _MonthGrid extends StatelessWidget {
  final String title, year;
  final List<DateTime> days;
  final String Function(int index, DateTime d) labelOf;
  final DateTime sel, today;
  final bool Function(DateTime d) marked;
  final VoidCallback onPrev, onNext;
  final ValueChanged<DateTime> onTap;

  const _MonthGrid({
    required this.title,
    required this.year,
    required this.days,
    required this.labelOf,
    required this.sel,
    required this.today,
    required this.marked,
    required this.onPrev,
    required this.onNext,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final lead = days.first.weekday - 1; // dushanbadan boshlanadi
    final rows = (lead + days.length + 6) ~/ 7;

    return Container(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(22),
        boxShadow: t.cardShadow,
      ),
      child: Column(
        children: [
          SizedBox(
            height: 40,
            child: Row(
              children: [
                IconButton(tooltip: UiStr.a11yOldingi, 
                  visualDensity: VisualDensity.compact,
                  onPressed: onPrev,
                  icon: Icon(Icons.chevron_left_rounded, color: t.mu),
                ),
                const SizedBox(width: 40),
                Expanded(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: t.tx, fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: 0.6),
                  ),
                ),
                SizedBox(
                  width: 40,
                  child: Text(year,
                      textAlign: TextAlign.right,
                      style: TextStyle(color: t.mu, fontSize: 14, fontWeight: FontWeight.w700)),
                ),
                IconButton(tooltip: UiStr.a11yKeyingi, 
                  visualDensity: VisualDensity.compact,
                  onPressed: onNext,
                  icon: Icon(Icons.chevron_right_rounded, color: t.mu),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 22,
            child: Row(children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Center(
                    child: Text(_wd[i],
                        style: TextStyle(
                          color: i == 4 ? t.ac : t.mu, // Juma
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        )),
                  ),
                ),
            ]),
          ),
          for (var r = 0; r < rows; r++)
            Expanded(
              child: Row(children: [
                for (var c = 0; c < 7; c++) Expanded(child: _cell(t, r * 7 + c - lead)),
              ]),
            ),
        ],
      ),
    );
  }

  Widget _cell(AppTokens t, int i) {
    if (i < 0 || i >= days.length) return const SizedBox.expand();
    final d = days[i];
    final isSel = _same(d, sel);
    final isToday = _same(d, today);
    final dot = marked(d);
    return Tappable(
      behavior: HitTestBehavior.opaque,
      selected: isSel,
      onTap: () => onTap(d),
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: isSel ? t.ac : null,
          borderRadius: BorderRadius.circular(12),
          border: isToday && !isSel ? Border.all(color: t.ac, width: 1.4) : null,
        ),
        // Raqam va nuqta ustma-ust tushmasin: nuqta raqam ostida alohida joyda turadi.
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                labelOf(i, d),
                style: TextStyle(
                  color: isSel ? t.onAc : t.tx,
                  fontSize: 16,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: dot ? (isSel ? t.onAc : t.ac) : Colors.transparent,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pastdagi qator: tanlangan kun (milodiy + hijriy), vazifalar soni va "+".
class _DayBar extends StatelessWidget {
  final DateTime day, today;
  final int count;
  final VoidCallback onOpen;
  final VoidCallback? onAdd;

  const _DayBar({required this.day, required this.today, required this.count, required this.onOpen, this.onAdd});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final h = HijriDate.fromGregorian(day);
    return Material(
      color: t.card,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onOpen,
        child: Container(
          height: 58,
          padding: const EdgeInsets.only(left: 16, right: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: t.bd),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_dayTitle(day, today),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: t.tx, fontSize: 14.5, fontWeight: FontWeight.w800)),
                    Text(
                      '${h.formatUz()} · ${count == 0 ? 'vazifa yo’q' : '$count ta vazifa'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.mu, fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              if (onAdd != null)
                IconButton(tooltip: UiStr.sQoshish, 
                  onPressed: onAdd,
                  icon: Icon(Icons.add_circle_rounded, color: t.ac, size: 30),
                ),
              Icon(Icons.chevron_right_rounded, color: t.mu),
              const SizedBox(width: 6),
            ],
          ),
        ),
      ),
    );
  }
}
