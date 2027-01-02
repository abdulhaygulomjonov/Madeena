import '../../core/models/keys.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/storage/original_import.dart';
import '../../core/storage/unified_store.dart';
import '../tables/original_common.dart';
import '../timeblock/time_block_logic.dart';
import '../timeblock/time_block_view.dart';
import '../timeblock/time_block_widgets.dart';
import '../tables/original_grid_screen.dart';
import '../../app/l10n/strings_ui.dart';

class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  static int _top = 0; // 0: Sectograph, 1: Time block
  Map<String, Object?>? _env;
  StreamSubscription<void>? _sub;

  @override
  void initState() {
    super.initState();
    _loadEnv();
    // Sinxron snapshotni almashtirsa, eski nusxa ustidan yozib yubormaymiz.
    final store = ref.read(unifiedStoreProvider);
    _sub = store.changes.listen((_) {
      if (mounted && _env != null) setState(() => _env = store.env);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _loadEnv() async {
    final env = await ref.read(unifiedStoreProvider).ensureLoaded();
    if (mounted) setState(() => _env = env);
  }

  Widget _topChip(AppTokens t, int i, String label, IconData icon) {
    final on = _top == i;
    return Expanded(
      child: Padding(
      padding: EdgeInsets.only(right: i == 0 ? 10 : 0),
      child: ChoiceChip(
        avatar: Icon(icon, size: 18, color: on ? t.onAc : t.tx),
        label: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
        selected: on,
        showCheckmark: false,
        selectedColor: t.ac,
        backgroundColor: t.card,
        side: BorderSide(color: on ? Colors.transparent : t.tx, width: 1.5),
        labelStyle: TextStyle(color: on ? t.onAc : t.tx, fontWeight: FontWeight.w700, fontSize: 15),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        onSelected: (_) => setState(() => _top = i),
      ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              _topChip(t, 0, 'Sectograph', Icons.donut_large_rounded),
              _topChip(t, 1, 'Time block', Icons.view_timeline_outlined),
            ],
          ),
        ),
        Expanded(child: _top == 0 ? _sectograph(context) : const TimeBlockView()),
      ],
    );
  }

  Widget _sectograph(BuildContext context) {
    final t = context.tokens;
    final day = ref.watch(tbDayProvider);
    final d = pk(day);
    final isToday = day == todayKey();
    final env = _env;
    final data = (env?[K.data] as Map?)?.cast<String, Object?>() ?? <String, Object?>{};

    void shift(int n) =>
        ref.read(tbDayProvider.notifier).state = keyOf(DateTime(d.year, d.month, d.day + n));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 108),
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
                  IconButton(tooltip: UiStr.a11yOldingi, 
                    onPressed: () => shift(-1),
                    icon: Icon(Icons.chevron_left_rounded, color: t.mu),
                  ),
                  Expanded(
                    child: Text(
                      '${fmtDay(day)}${isToday ? ' (bugun)' : ''}',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: t.tx, fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(tooltip: UiStr.a11yKeyingi, 
                    onPressed: () => shift(1),
                    icon: Icon(Icons.chevron_right_rounded, color: t.mu),
                  ),
                  // Katta shriftda tugma qatordan chiqib ketmasligi uchun.
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 110),
                    child: TextButton(
                      onPressed: () => ref.read(tbDayProvider.notifier).state = todayKey(),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          StringsUz.today,
                          style: TextStyle(color: t.mu, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              DayChart(data: data, dayKey: day),
            ],
          ),
        ),
        ..._buildStwCards(context),
      ],
    );
  }

  /// Jadvalni eng yangi nusxadan ochadi. Oyna ochiq turganda bulut o'zgarishi qo'llanmaydi.
  Future<void> _openTable(Object? tid) async {
    final store = ref.read(unifiedStoreProvider);
    final env = store.env;
    Map<String, Object?>? table;
    for (final x in (((env[K.data] as Map)[K.tb] as Map)[K.tables] as List)) {
      if (x is Map<String, Object?> && x[K.id] == tid) table = x;
    }
    if (table == null) return; // boshqa qurilmada o'chirilgan
    final found = table;
    store.editing++;
    try {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => OriginalGridScreen(env, found, onSaved: () => store.saveEdited(env)),
        ),
      );
    } finally {
      store.editing--;
    }
    await _loadEnv();
  }

  /// Kartani eng yangi nusxadan olib tashlaydi.
  Future<void> _removeCard(Map card) async {
    final store = ref.read(unifiedStoreProvider);
    final env = store.env;
    ((env[K.data] as Map)[K.stw] as List).removeWhere(
      (x) => x is Map && x[K.tid] == card[K.tid] && x[K.k] == card[K.k] && x[K.c] == card[K.c],
    );
    await store.saveEdited(env);
    await _loadEnv();
  }

  List<Widget> _buildStwCards(BuildContext context) {
    final tk = context.tokens;
    final env = _env;
    if (env == null) return const [];
    final data = env[K.data] as Map?;
    final stw = (data?[K.stw] as List?) ?? const [];
    final tables = ((data?[K.tb] as Map?)?[K.tables] as List?) ?? const [];
    if (stw.isEmpty) return const [];

    Map? findTable(Object? tid) {
      for (final x in tables) {
        if (x is Map && x[K.id] == tid) return x;
      }
      return null;
    }

    final out = <Widget>[];
    for (final raw in stw) {
      if (raw is! Map) continue;
      final t = findTable(raw[K.tid]);
      if (t == null) continue;
      final cols = (t[K.cols] as List?) ?? const [];
      final rows = (t[K.rows] as List?) ?? const [];
      final kind = '${raw[K.k] ?? 'check'}';
      final cid = raw[K.c];
      Map? col;
      for (final c in cols) {
        if (c is Map && c[K.id] == cid) {
          col = c;
          break;
        }
      }
      final title = '${t[K.n]}${(kind != 'check' && col != null) ? ' · ${col[K.n]}' : ''}';

      Widget body;
      if (kind == 'check') {
        final cc = cols.where((c) => c is Map && c[K.t] == 'check').cast<Map>().toList();
        var done = 0, tot = 0;
        for (final r in rows) {
          if (r is! Map) continue;
          final v = (r[K.v] as Map?) ?? const {};
          for (final c in cc) {
            tot++;
            if (jsTruthy(v['${c[K.id]}'])) done++;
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
          final num? v = num.tryParse('${r[K.v]?['${col[K.id]}'] ?? ''}');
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
          final s = '${r[K.v]?['${col[K.id]}'] ?? ''}'.trim();
          if (s.isNotEmpty) counts[s] = (counts[s] ?? 0) + 1;
        }
        final top = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
        final shown = top.take(8).toList();
        final mx = shown.isEmpty ? 1 : shown.first.value;
        body = shown.isEmpty
            ? Text(UiStr.sMalumotYoq, style: TextStyle(color: tk.mu))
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
                  IconButton(tooltip: UiStr.a11yQoshimcha, 
                    icon: Icon(Icons.more_vert_rounded, color: tk.mu),
                    onPressed: () async {
                      final act = await pickMenu(context, title, {
                        K.open: 'Jadvalni ochish',
                        K.del: 'Statistikadan olib tashlash',
                      });
                      if (act == 'open' && mounted) {
                        await _openTable(raw[K.tid]);
                      } else if (act == 'del' && context.mounted) {
                        if (await confirmDelete(context, 'Statistikadan olib tashlansinmi?') && mounted) {
                          await _removeCard(raw);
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
