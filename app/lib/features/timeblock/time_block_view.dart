import '../../core/widgets/tappable.dart';
import '../../core/app_log.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/storage/unified_store.dart';
import '../../core/widgets/modal_sheet.dart';
import '../notifications/notif_service.dart';
import '../tables/original_common.dart' show confirmDelete;
import 'time_block_consts.dart';
import 'time_block_logic.dart';
import 'time_block_widgets.dart';
import '../../app/l10n/strings_ui.dart';

part 'time_block_pickers.dart';
part 'time_block_block_editor.dart';
part 'time_block_act_editor.dart';
part 'time_block_repeat_editor.dart';

void _resyncNotifs(WidgetRef ref) {
  try {
    ref.read(notifServiceProvider).syncAllNotifications();
  } catch (err, stack) { AppLog.error(err, stack); }
}

bool _isDone(Map bdone, String key) {
  final v = bdone[key];
  return v != null && v != false && v != 0;
}

/// Statistika → "Time block". Asl ilovadagi "Bugun" bo'limi (Kun jadvali /
/// Faoliyatlar, bloklar, takrorlash, rang va stikerlar).
class TimeBlockView extends ConsumerStatefulWidget {
  const TimeBlockView({super.key});

  @override
  ConsumerState<TimeBlockView> createState() => _TimeBlockViewState();
}

class _TimeBlockViewState extends ConsumerState<TimeBlockView> {
  static String _sv = 'day'; // 'day' | 'act'
  bool _ready = false;
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final store = ref.read(unifiedStoreProvider);
    await store.ensureLoaded();
    // Asl `migrate()`: faoliyatlar bo'sh bo'lsa standart 6 tasi (faqat xotirada;
    // birinchi saqlashda yoziladi). Mavjud ma'lumotga tegilmaydi.
    seedDefaultActs(store.data);
    _sub = store.changes.listen((_) {
      if (mounted) setState(() {});
    });
    if (mounted) setState(() => _ready = true);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Map<String, dynamic> get _data => ref.read(unifiedStoreProvider).data;

  void _shift(int d) {
    final cur = pk(ref.read(tbDayProvider));
    ref.read(tbDayProvider.notifier).state = keyOf(DateTime(cur.year, cur.month, cur.day + d));
  }

  Future<void> _toggle(dynamic id, String day) async {
    await ref.read(unifiedStoreProvider).mutateData((d) {
      final bd = d['bdone'] as Map;
      final k = '${idStr(id)}|$day';
      if (bd[k] != null) {
        bd.remove(k);
      } else {
        bd[k] = 1;
      }
    });
    _resyncNotifs(ref);
  }

  Future<void> _openBlock({dynamic id, String? s, String? e}) async {
    await showAppModal<void>(
      context: context,
      title: id == null ? 'Yangi blok' : 'Blokni tahrirlash',
      flexChild: true,
      child: _BlockEditor(blockId: id, initS: s, initE: e, day: ref.read(tbDayProvider)),
    );
  }

  Future<void> _openAct([dynamic id]) async {
    await showAppModal<dynamic>(
      context: context,
      title: id == null ? 'Yangi faoliyat' : 'Faoliyatni tahrirlash',
      flexChild: true,
      child: _ActEditor(actId: id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (!_ready) return const Center(child: CircularProgressIndicator());
    final day = ref.watch(tbDayProvider);
    return Stack(
      children: [
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: _seg(t),
            ),
            Expanded(child: _sv == 'day' ? _dayView(t, day) : _actView(t)),
          ],
        ),
        if (_sv == 'day')
          Positioned(
            right: 16,
            bottom: 96,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: t.ac,
                foregroundColor: t.onAc,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              ),
              onPressed: () => _openBlock(),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text(UiStr.sBlok, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ),
          ),
      ],
    );
  }

  Widget _seg(AppTokens t) {
    Widget item(String v, String label) {
      final on = _sv == v;
      return Expanded(
        child: Tappable(minTap: true, 
          behavior: HitTestBehavior.opaque,
          selected: on,
          onTap: () => setState(() => _sv = v),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: on ? t.ac : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Text(label,
                style: TextStyle(color: on ? t.onAc : t.tx, fontWeight: FontWeight.w700, fontSize: 14.5)),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: t.bd),
      ),
      child: Row(children: [item('day', 'Kun jadvali'), item('act', 'Faoliyatlar')]),
    );
  }

  Widget _dayView(AppTokens t, String day) {
    final data = _data;
    final bdone = (data['bdone'] as Map? ?? const {});
    final segs = daySegs(data, day);
    var cur = 0, tot = 0, dn = 0;
    final rows = <Widget>[];

    Widget timeRow(String time, Widget card) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 50,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(time,
                      style: TextStyle(
                        color: t.mu,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      )),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: card),
            ],
          ),
        );

    Widget gap(int a, int b) => timeRow(
          hm(a),
          DashedBox(
            color: t.bd,
            onTap: () => _openBlock(s: hm(a), e: b >= 1440 ? '00:00' : hm(b)),
            child: Container(
              constraints: const BoxConstraints(minHeight: 54),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.centerLeft,
              child: Text(durText(b - a),
                  style: TextStyle(color: t.mu, fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          ),
        );

    for (final g in segs) {
      if (g.s > cur) rows.add(gap(cur, g.s));
      final b = g.b;
      final a = actOf(data, b['a']);
      final done = _isDone(bdone, '${idStr(b['id'])}|$day');
      if (!g.tail) {
        tot++;
        if (done) dn++;
      }
      final title = '${b['title'] ?? ''}';
      final desc = '${b['desc'] ?? ''}';
      rows.add(timeRow(
        hm(g.s),
        Tappable(
          behavior: HitTestBehavior.opaque,
          onTap: () => _openBlock(id: b['id']),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: t.bd),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Padding(
                  padding: EdgeInsets.only(right: g.tail ? 0 : 34),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ActPill(name: '${a['n']}', icon: '${a['i'] ?? 'dot'}', color: hexColor(a['c'])),
                      if (title.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(title, style: TextStyle(color: t.tx, fontSize: 16)),
                        ),
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${durText(g.e - g.s)} · ${hm(g.s)}–${hm(g.e)}'
                          '${g.tail ? ' · oldingi kundan davom' : repTxt(b)}',
                          style: TextStyle(color: t.mu, fontSize: 14),
                        ),
                      ),
                      if (desc.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(desc, style: TextStyle(color: t.mu, fontSize: 14)),
                        ),
                    ],
                  ),
                ),
                if (!g.tail)
                  Positioned(
                    right: -8,
                    top: -8,
                    child: Checkbox(
                      value: done,
                      activeColor: t.ac,
                      checkColor: t.onAc,
                      onChanged: (_) => _toggle(b['id'], day),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ));
      cur = math.max(cur, g.e);
    }
    if (cur < 1440) rows.add(gap(cur, 1440));

    final today = day == todayKey();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 170),
      children: [
        Row(
          children: [
            IconButton(tooltip: UiStr.a11yOldingi, 
              onPressed: () => _shift(-1),
              icon: Icon(Icons.chevron_left_rounded, color: t.mu),
            ),
            Expanded(
              child: Text(
                '${fmtDay(day)}${today ? ' (bugun)' : ''}',
                textAlign: TextAlign.center,
                style: TextStyle(color: t.tx, fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(tooltip: UiStr.a11yKeyingi, 
              onPressed: () => _shift(1),
              icon: Icon(Icons.chevron_right_rounded, color: t.mu),
            ),
            TextButton(
              onPressed: () => ref.read(tbDayProvider.notifier).state = todayKey(),
              child: Text(UiStr.sBugun, style: TextStyle(color: t.mu, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 0, 0, 12),
          child: Text(
            tot > 0 ? 'Bajarilgan: $dn / $tot blok' : 'Bo’sh joyni bossangiz, shu vaqtga blok qo’shiladi',
            textAlign: TextAlign.center,
            style: TextStyle(color: t.mu, fontSize: 13),
          ),
        ),
        ...rows,
      ],
    );
  }

  Widget _actView(AppTokens t) {
    final data = _data;
    final acts = (data['acts'] as List? ?? const []).whereType<Map>().toList();
    final blocks = (data['blocks'] as List? ?? const []).whereType<Map>().toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
      children: [
        if (acts.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: Text(UiStr.sFaoliyatYoqPastdagiTugma, style: TextStyle(color: t.mu)),
            ),
          ),
        for (final a in acts)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Tappable(
              behavior: HitTestBehavior.opaque,
              onTap: () => _openAct(a['id']),
              child: Row(
                children: [
                  Flexible(
                    child: ActPill(name: '${a['n']}', icon: '${a['i'] ?? 'dot'}', color: hexColor(a['c'])),
                  ),
                  const SizedBox(width: 10),
                  Builder(builder: (_) {
                    final n = blocks.where((b) => b['a'] == a['id']).length;
                    return n > 0 ? Text('$n ta blok', style: TextStyle(color: t.mu, fontSize: 13)) : const SizedBox();
                  }),
                ],
              ),
            ),
          ),
        const SizedBox(height: 6),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: t.ac,
            foregroundColor: t.onAc,
            padding: const EdgeInsets.symmetric(vertical: 15),
          ),
          onPressed: () => _openAct(),
          child: const Text(UiStr.sYangiFaoliyat2, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        ),
      ],
    );
  }
}
