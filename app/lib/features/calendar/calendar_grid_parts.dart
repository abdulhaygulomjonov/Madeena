part of 'calendar_screen.dart';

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
            height: MediaQuery.textScalerOf(context).scale(22),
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
          height: MediaQuery.textScalerOf(context).scale(58),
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
