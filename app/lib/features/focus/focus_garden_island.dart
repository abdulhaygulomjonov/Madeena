// Fokus: izometrik bog' orol ko'rinishi.
part of 'focus_screen.dart';

/// Izometrik orol, 6x6 katak. Daraxtni bossangiz — qaysi vazifaga qancha vaqt ketgani ko'rinadi.
class _GardenIsland extends StatefulWidget {
  final List<Map<String, dynamic>> sessions;
  final int Function(Map<String, dynamic>) speciesOf;
  final String Function(Map<String, dynamic>) taskName;
  final void Function(Map<String, dynamic>) onEditNote;
  const _GardenIsland({required this.sessions, required this.speciesOf, required this.taskName, required this.onEditNote});

  static const _order = [21, 14, 15, 8, 20, 26, 19, 9, 10, 25, 28, 16, 33, 27, 3, 13, 22, 7, 23, 6, 34, 11, 12, 24, 1, 32, 18, 2, 31, 4, 29, 17, 35, 0, 5, 30];
  static const _mo = ['yan', 'fev', 'mar', 'apr', 'may', 'iyn', 'iyl', 'avg', 'sen', 'okt', 'noy', 'dek'];

  static Offset _point(int cell) {
    final u = (cell % 6 + .5) / 6, v = (cell ~/ 6 + .5) / 6;
    const top = Offset(.5, .003), right = Offset(.999, .288), left = Offset(.005, .29), bottom = Offset(.5, .602);
    return top * ((1 - u) * (1 - v)) + right * (u * (1 - v)) + left * ((1 - u) * v) + bottom * (u * v);
  }

  @override
  State<_GardenIsland> createState() => _GardenIslandState();
}

class _GardenIslandState extends State<_GardenIsland> {
  int? _sel;

  String _when(Map<String, dynamic> s) {
    final ms = s['t'];
    if (ms is! num) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(ms.toInt());
    final hh = d.hour.toString().padLeft(2, '0'), mm = d.minute.toString().padLeft(2, '0');
    return '${d.day}-${_GardenIsland._mo[d.month - 1]} · $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final ses = widget.sessions;
    final sel = (_sel != null && _sel! < ses.length) ? _sel : null;
    // Orqadagi daraxtlar birinchi chiziladi.
    final trees = [for (var n = 0; n < ses.length; n++) (n, _GardenIsland._order[n], widget.speciesOf(ses[n]))]
      ..sort((a, b) => (a.$2 ~/ 6 + a.$2 % 6).compareTo(b.$2 ~/ 6 + b.$2 % 6));
    return AspectRatio(
      aspectRatio: 1000 / 969,
      child: LayoutBuilder(builder: (_, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final ts = w * .145;
        Widget? bubble;
        if (sel != null) {
          final s = ses[sel];
          final p = _GardenIsland._point(_GardenIsland._order[sel]);
          final bw = min(w * .72, 240.0);
          final left = (p.dx * w - bw / 2).clamp(0.0, max(0.0, w - bw)).toDouble();
          final top = max(0.0, p.dy * h - ts * .86 - 6);
          final m = (s['m'] is num) ? (s['m'] as num).toInt() : 0;
          final note = '${s['nt'] ?? ''}'.trim();
          bubble = Positioned(
            left: left,
            top: top,
            width: bw,
            child: FractionalTranslation(
              translation: const Offset(0, -1),
              child: GestureDetector(
                onTap: () => setState(() => _sel = null),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: t.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: t.ac, width: 2),
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(widget.taskName(s),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: t.ac, fontSize: 14, fontWeight: FontWeight.w800)),
                    Text('${fmtMinutes(m)}  ·  ${_when(s)}',
                        textAlign: TextAlign.center, style: TextStyle(color: t.mu, fontSize: 12)),
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(note,
                          maxLines: 6,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: t.tx, fontSize: 13)),
                    ],
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => widget.onEditNote(s),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 2),
                        child: Text(note.isEmpty ? '＋ Izoh qo’shish' : '✎ Izohni o’zgartirish',
                            style: TextStyle(color: t.ac, fontSize: 12, fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          );
        }
        return Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => setState(() => _sel = null),
              child: Image.asset('assets/img/garden/island.webp'),
            ),
          ),
          for (final tree in trees)
            Positioned(
              left: _GardenIsland._point(tree.$2).dx * w,
              top: _GardenIsland._point(tree.$2).dy * h,
              width: ts,
              height: ts,
              child: FractionalTranslation(
                translation: const Offset(-.5, -.86),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _sel = sel == tree.$1 ? null : tree.$1),
                  child: AnimatedScale(
                    scale: sel == tree.$1 ? 1.12 : 1,
                    duration: const Duration(milliseconds: 150),
                    child: Image.asset(treeAsset(tree.$3, 10), semanticLabel: StringsUz.a11yDaraxt),
                  ),
                ),
              ),
            ),
          if (bubble != null) bubble,
        ]);
      }),
    );
  }
}
