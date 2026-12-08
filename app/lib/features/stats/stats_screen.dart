import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/storage/original_import.dart';
import '../../core/storage/unified_store.dart';
import '../tables/original_common.dart';
import '../tables/original_grid_screen.dart';

class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  DateTime _day = DateTime.now();
  Map<String, dynamic>? _env;

  @override
  void initState() {
    super.initState();
    _loadEnv();
  }

  Future<void> _loadEnv() async {
    final env = await ref.read(unifiedStoreProvider).ensureLoaded();
    if (mounted) setState(() => _env = env);
  }

  String _fmtDate(DateTime d) {
    const months = [
      'yanvar', 'fevral', 'mart', 'aprel', 'may', 'iyun',
      'iyul', 'avgust', 'sentabr', 'oktabr', 'noyabr', 'dekabr'
    ];
    final now = DateTime.now();
    final isToday = d.year == now.year && d.month == now.month && d.day == now.day;
    return '${d.day} ${months[d.month - 1]} ${d.year}${isToday ? ' (bugun)' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final now = DateTime.now();
    final minuteAngle = ((now.hour * 60 + now.minute) / 1440.0) * 2 * math.pi - math.pi / 2;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: t.bd),
            boxShadow: t.cardShadow,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => setState(() => _day = _day.subtract(const Duration(days: 1))),
                    icon: Icon(Icons.chevron_left_rounded, color: t.mu),
                  ),
                  Expanded(
                    child: Text(
                      _fmtDate(_day),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: t.tx,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _day = _day.add(const Duration(days: 1))),
                    icon: Icon(Icons.chevron_right_rounded, color: t.mu),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _day = DateTime.now()),
                    child: Text(
                      StringsUz.today,
                      style: TextStyle(color: t.mu, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: 240,
                height: 240,
                child: CustomPaint(
                  painter: _ClockRingPainter(
                    ringColor: t.bd.withValues(alpha: 0.7),
                    needleColor: t.tx,
                    labelColor: t.mu,
                    needleAngle: minuteAngle,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Bo’sh vaqt', style: TextStyle(color: t.mu, fontSize: 12.5)),
                        const SizedBox(height: 2),
                        Text(
                          '24 s 0 d',
                          style: TextStyle(
                            color: t.tx,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text('kunning 100%', style: TextStyle(color: t.mu, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Bu kunda blok yo’q. “Jadval” bo’limidan blok qo’shing.',
                textAlign: TextAlign.center,
                style: TextStyle(color: t.mu, fontSize: 13),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: t.bg.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(color: t.bd, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bo’sh vaqt',
                          style: TextStyle(color: t.tx, fontSize: 14.5, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '24 soat · 100.0%',
                          style: TextStyle(color: t.mu, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        ..._buildStwCards(context),
      ],
    );
  }

  List<Widget> _buildStwCards(BuildContext context) {
    final tk = context.tokens;
    final env = _env;
    if (env == null) return const [];
    final stw = (env['data']?['stw'] as List?) ?? const [];
    final tables = (env['data']?['tb']?['tables'] as List?) ?? const [];
    if (stw.isEmpty) return const [];

    Map? findTable(dynamic tid) {
      for (final x in tables) {
        if (x is Map && x['id'] == tid) return x;
      }
      return null;
    }

    final out = <Widget>[];
    for (final raw in stw) {
      if (raw is! Map) continue;
      final t = findTable(raw['tid']);
      if (t == null) continue;
      final cols = (t['cols'] as List?) ?? const [];
      final rows = (t['rows'] as List?) ?? const [];
      final kind = '${raw['k'] ?? 'check'}';
      final cid = raw['c'];
      Map? col;
      for (final c in cols) {
        if (c is Map && c['id'] == cid) {
          col = c;
          break;
        }
      }
      final title = '${t['n']}${(kind != 'check' && col != null) ? ' · ${col['n']}' : ''}';

      Widget body;
      if (kind == 'check') {
        final cc = cols.where((c) => c is Map && c['t'] == 'check').cast<Map>().toList();
        var done = 0, tot = 0;
        for (final r in rows) {
          if (r is! Map) continue;
          final v = (r['v'] as Map?) ?? const {};
          for (final c in cc) {
            tot++;
            if (jsTruthy(v['${c['id']}'])) done++;
          }
        }
        final pct = tot == 0 ? 0.0 : done / tot;
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('${(pct * 100).round()}%', style: TextStyle(color: tk.ac, fontSize: 26, fontWeight: FontWeight.w800)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Bajarilgan: $done', style: TextStyle(color: tk.tx, fontWeight: FontWeight.w700)),
                      Text('Bajarilmagan: ${tot - done} · Jami: $tot', style: TextStyle(color: tk.mu, fontSize: 12.5)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(value: pct, minHeight: 8, color: tk.ac, backgroundColor: tk.bd),
            ),
          ],
        );
      } else if (kind == 'sum' && col != null) {
        double total = 0;
        int cnt = 0;
        final vals = <double>[];
        for (final r in rows) {
          if (r is! Map) continue;
          final num? v = num.tryParse('${r['v']?['${col['id']}'] ?? ''}');
          if (v != null) {
            final d = v.toDouble();
            total += d;
            cnt++;
            vals.add(d);
          }
        }
        final recent = vals.length > 24 ? vals.sublist(vals.length - 24) : vals;
        final mx = recent.fold<double>(1e-9, math.max);
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(fmtNum(total), style: TextStyle(color: tk.tx, fontSize: 26, fontWeight: FontWeight.w800)),
            if (recent.isNotEmpty) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 64,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final v in recent)
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          height: math.max(2, (v / mx) * 60),
                          decoration: BoxDecoration(color: tk.ac, borderRadius: BorderRadius.circular(2)),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              'Yozuvlar: $cnt${cnt > 0 ? ' · O’rtacha: ${fmtNum(total / cnt)}' : ''}',
              style: TextStyle(color: tk.mu, fontSize: 12.5),
            ),
          ],
        );
      } else if (col != null) {
        final counts = <String, int>{};
        for (final r in rows) {
          if (r is! Map) continue;
          final s = '${r['v']?['${col['id']}'] ?? ''}'.trim();
          if (s.isNotEmpty) counts[s] = (counts[s] ?? 0) + 1;
        }
        final top = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
        final shown = top.take(8).toList();
        final mx = shown.isEmpty ? 1 : shown.first.value;
        body = shown.isEmpty
            ? Text('Ma’lumot yo’q', style: TextStyle(color: tk.mu))
            : Column(
                children: [
                  for (final e in shown)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          SizedBox(width: 96, child: Text(e.key, overflow: TextOverflow.ellipsis, style: TextStyle(color: tk.tx, fontSize: 13))),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(value: e.value / mx, minHeight: 8, color: tk.ac, backgroundColor: tk.bd),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text('${e.value}', style: TextStyle(color: tk.tx, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                ],
              );
      } else {
        body = const SizedBox.shrink();
      }

      out.add(
        Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tk.card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: tk.bd),
            boxShadow: tk.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(title, style: TextStyle(color: tk.tx, fontSize: 16, fontWeight: FontWeight.w800))),
                  IconButton(
                    icon: Icon(Icons.more_vert_rounded, color: tk.mu),
                    onPressed: () async {
                      final act = await pickMenu(context, title, {
                        'open': 'Jadvalni ochish',
                        'del': 'Statistikadan olib tashlash',
                      });
                      if (act == 'open' && context.mounted) {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => OriginalGridScreen(
                              env,
                              t as Map<String, dynamic>,
                              onSaved: () => ref.read(unifiedStoreProvider).replaceEnvelope(env),
                            ),
                          ),
                        );
                        _loadEnv();
                      } else if (act == 'del' && context.mounted) {
                        if (await confirmDelete(context, 'Statistikadan olib tashlansinmi?')) {
                          stw.remove(raw);
                          await ref.read(unifiedStoreProvider).replaceEnvelope(env);
                          _loadEnv();
                        }
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 6),
              body,
            ],
          ),
        ),
      );
    }
    return out;
  }
}

class _ClockRingPainter extends CustomPainter {
  final Color ringColor;
  final Color needleColor;
  final Color labelColor;
  final double needleAngle;

  const _ClockRingPainter({
    required this.ringColor,
    required this.needleColor,
    required this.labelColor,
    required this.needleAngle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = size.width * 0.38;
    final ringPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 28;
    canvas.drawCircle(center, outerR, ringPaint);

    final needlePaint = Paint()
      ..color = needleColor
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    final innerStart = Offset(
      center.dx + math.cos(needleAngle) * (outerR * 0.35),
      center.dy + math.sin(needleAngle) * (outerR * 0.35),
    );
    final outerEnd = Offset(
      center.dx + math.cos(needleAngle) * (outerR + 18),
      center.dy + math.sin(needleAngle) * (outerR + 18),
    );
    canvas.drawLine(innerStart, outerEnd, needlePaint);
    canvas.drawCircle(outerEnd, 4, Paint()..color = needleColor);

    void drawHour(String text, Offset pos) {
      final tp = TextPainter(
        text: TextSpan(text: text, style: TextStyle(color: labelColor, fontSize: 11.5)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    }

    drawHour('00', Offset(center.dx, center.dy - outerR - 26));
    drawHour('06', Offset(center.dx + outerR + 26, center.dy));
    drawHour('12', Offset(center.dx, center.dy + outerR + 26));
    drawHour('18', Offset(center.dx - outerR - 26, center.dy));
  }

  @override
  bool shouldRepaint(covariant _ClockRingPainter oldDelegate) =>
      oldDelegate.needleAngle != needleAngle || oldDelegate.ringColor != ringColor;
}
