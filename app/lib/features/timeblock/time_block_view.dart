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
              label: const Text('Blok', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ),
          ),
      ],
    );
  }

  Widget _seg(AppTokens t) {
    Widget item(String v, String label) {
      final on = _sv == v;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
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
        GestureDetector(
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
            IconButton(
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
            IconButton(
              onPressed: () => _shift(1),
              icon: Icon(Icons.chevron_right_rounded, color: t.mu),
            ),
            TextButton(
              onPressed: () => ref.read(tbDayProvider.notifier).state = todayKey(),
              child: Text('Bugun', style: TextStyle(color: t.mu, fontWeight: FontWeight.w700)),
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
              child: Text('Faoliyat yo’q. Pastdagi tugma bilan qo’shing.', style: TextStyle(color: t.mu)),
            ),
          ),
        for (final a in acts)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GestureDetector(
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
          child: const Text('+ Yangi faoliyat', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        ),
      ],
    );
  }
}

// ===========================================================================
// Umumiy yordamchilar
// ===========================================================================

Widget _label(AppTokens t, String s) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text(s, style: TextStyle(color: t.mu, fontSize: 12.5, fontWeight: FontWeight.w700)),
    );

Widget _pickBox(AppTokens t, String text, VoidCallback onTap) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: t.bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.bd),
        ),
        child: Text(text, style: TextStyle(color: t.tx, fontSize: 16)),
      ),
    );

Future<String?> _pickTime(BuildContext ctx, String cur) async {
  var h = 9, m = 0;
  try {
    h = int.parse(cur.split(':')[0]);
    m = int.parse(cur.split(':')[1]);
  } catch (err, stack) { AppLog.error(err, stack); }
  final r = await showTimePicker(
    context: ctx,
    initialTime: TimeOfDay(hour: h, minute: m),
    builder: (c, w) => MediaQuery(
      data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
      child: w!,
    ),
  );
  return r == null ? null : '${p2(r.hour)}:${p2(r.minute)}';
}

Future<String?> _pickDate(BuildContext ctx, String cur) async {
  var init = DateTime.now();
  try {
    init = pk(cur);
  } catch (err, stack) { AppLog.error(err, stack); }
  final r = await showDatePicker(
    context: ctx,
    initialDate: init,
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
  );
  return r == null ? null : keyOf(r);
}

// ===========================================================================
// Blok tahrirlash oynasi
// ===========================================================================

class _BlockEditor extends ConsumerStatefulWidget {
  final dynamic blockId;
  final String? initS;
  final String? initE;
  final String day;
  const _BlockEditor({this.blockId, this.initS, this.initE, required this.day});

  @override
  ConsumerState<_BlockEditor> createState() => _BlockEditorState();
}

class _BlockEditorState extends ConsumerState<_BlockEditor> {
  dynamic _act;
  String _date = '';
  String _s = '09:00';
  String _e = '10:00';
  Map<String, dynamic>? _rp;
  int _n = -1;
  final _title = TextEditingController();
  final _desc = TextEditingController();
  String _err = '';

  Map<String, dynamic> get _data => ref.read(unifiedStoreProvider).data;

  @override
  void initState() {
    super.initState();
    final data = _data;
    final acts = (data['acts'] as List? ?? const []);
    Map? b;
    if (widget.blockId != null) {
      for (final x in (data['blocks'] as List? ?? const [])) {
        if (x is Map && x['id'] == widget.blockId) b = x;
      }
    }
    if (b != null) {
      _act = b['a'];
      _date = '${b['d']}';
      _s = '${b['s']}';
      _e = '${b['e']}';
      _rp = b['rp'] is Map ? rpClone(b['rp'] as Map) : rpFromOld(b);
      _n = (b['n'] == null || b['n'] == '') ? -1 : asInt(b['n'], -1);
      _title.text = '${b['title'] ?? ''}';
      _desc.text = '${b['desc'] ?? ''}';
    } else {
      _act = acts.isNotEmpty && acts.first is Map ? (acts.first as Map)['id'] : 0;
      _date = widget.day;
      _s = widget.initS ?? '09:00';
      _e = widget.initE ?? '10:00';
      if (_e == '24:00') _e = '00:00';
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  String get _durText {
    if (_s.isEmpty || _e.isEmpty || _s == _e) return 'Davomiyligi: 0 daq';
    final a = m2(_s), z = m2(_e);
    return 'Davomiyligi: ${durText(z > a ? z - a : 1440 - a + z)}';
  }

  Future<void> _newAct() async {
    final id = await showAppModal<dynamic>(
      context: context,
      title: 'Yangi faoliyat',
      flexChild: true,
      child: const _ActEditor(actId: null),
    );
    if (id != null && mounted) setState(() => _act = id);
  }

  Future<void> _pickRepeat() async {
    final res = await showAppModal<_RpPick>(
      context: context,
      title: 'Takrorlash',
      flexChild: true,
      child: _RepeatEditor(initial: _rp, start: _date.isEmpty ? widget.day : _date),
    );
    if (res != null && mounted) setState(() => _rp = res.rp);
  }

  Future<void> _save() async {
    if (_act == null || _act == 0) {
      setState(() => _err = 'Avval faoliyat tanlang');
      return;
    }
    if (_s.isEmpty || _e.isEmpty || _date.isEmpty || _s == _e) {
      setState(() => _err = 'Sana va vaqtni to’g’ri kiriting');
      return;
    }
    final rp = _rp == null ? null : rpClone(_rp!);
    final o = <String, dynamic>{
      'a': _act,
      'd': _date,
      's': _s,
      'e': _e,
      'rp': rp,
      'rep': rp != null ? 'rp' : 'none',
      'title': _title.text.trim(),
      'desc': _desc.text.trim(),
      'n': _n >= 0 ? _n : null,
    };
    final id = widget.blockId;
    await ref.read(unifiedStoreProvider).mutateData((d) {
      final blocks = d['blocks'] as List;
      if (id != null) {
        for (final b in blocks) {
          if (b is Map && b['id'] == id) b.addAll(o);
        }
      } else {
        o['id'] = newUid();
        blocks.add(o);
      }
    });
    _resyncNotifs(ref);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    if (!await confirmDelete(context, 'Blok o’chirilsinmi?')) return;
    final id = widget.blockId;
    await ref.read(unifiedStoreProvider).mutateData((d) {
      (d['blocks'] as List).removeWhere((b) => b is Map && b['id'] == id);
      (d['bdone'] as Map).removeWhere((k, _) => '$k'.startsWith('${idStr(id)}|'));
    });
    _resyncNotifs(ref);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final acts = (_data['acts'] as List? ?? const []).whereType<Map>().toList();
    final remOpts = [...kReminderOpts];
    if (!remOpts.any((o) => o.$1 == _n)) remOpts.add((_n, '$_n daqiqa oldin'));

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _label(t, 'Faoliyat'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final a in acts)
                      ActPill(
                        name: '${a['n']}',
                        icon: '${a['i'] ?? 'dot'}',
                        color: hexColor(a['c']),
                        selected: a['id'] == _act,
                        onTap: () => setState(() => _act = a['id']),
                      ),
                    OutlinedButton(
                      onPressed: _newAct,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: t.tx,
                        side: BorderSide(color: t.bd),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text('+ Yangi'),
                    ),
                  ],
                ),
                _label(t, 'Sana'),
                _pickBox(t, _date, () async {
                  final v = await _pickDate(context, _date);
                  if (v != null) setState(() => _date = v);
                }),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _label(t, 'Boshlanish'),
                          _pickBox(t, _s, () async {
                            final v = await _pickTime(context, _s);
                            if (v != null) setState(() => _s = v);
                          }),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _label(t, 'Tugash'),
                          _pickBox(t, _e, () async {
                            final v = await _pickTime(context, _e);
                            if (v != null) setState(() => _e = v);
                          }),
                        ],
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_durText, style: TextStyle(color: t.mu, fontSize: 13)),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _pickRepeat,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: t.tx,
                    side: BorderSide(color: t.bd),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text('↻  ${_rp != null ? rpLabel(_rp!) : 'Takrorlanmasin'}'),
                ),
                _label(t, 'Eslatma'),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: t.bg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: t.bd),
                  ),
                  child: DropdownButton<int>(
                    value: _n,
                    isExpanded: true,
                    underline: const SizedBox(),
                    dropdownColor: t.card,
                    style: TextStyle(color: t.tx, fontSize: 16),
                    items: [
                      for (final o in remOpts) DropdownMenuItem<int>(value: o.$1, child: Text(o.$2)),
                    ],
                    onChanged: (v) => setState(() => _n = v ?? -1),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _title,
                  style: TextStyle(color: t.tx),
                  decoration: const InputDecoration(hintText: 'Sarlavha (ixtiyoriy)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _desc,
                  minLines: 2,
                  maxLines: 4,
                  style: TextStyle(color: t.tx),
                  decoration: const InputDecoration(hintText: 'Izoh (ixtiyoriy)'),
                ),
                if (_err.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(_err, style: TextStyle(color: t.rd, fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: t.ac,
            foregroundColor: t.onAc,
            padding: const EdgeInsets.symmetric(vertical: 15),
          ),
          onPressed: _save,
          child: const Text('Saqlash', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        ),
        if (widget.blockId != null)
          TextButton(
            onPressed: _delete,
            child: Text('Blokni o’chirish', style: TextStyle(color: t.rd, fontWeight: FontWeight.w700)),
          ),
      ],
    );
  }
}

// ===========================================================================
// Faoliyat tahrirlash oynasi (nom, rang, stiker)
// ===========================================================================

class _ActEditor extends ConsumerStatefulWidget {
  final dynamic actId;
  const _ActEditor({required this.actId});

  @override
  ConsumerState<_ActEditor> createState() => _ActEditorState();
}

class _ActEditorState extends ConsumerState<_ActEditor> {
  final _name = TextEditingController();
  String _icon = 'dot';
  String _color = kTbDefaultCols[7];
  String _err = '';

  Map<String, dynamic> get _data => ref.read(unifiedStoreProvider).data;

  @override
  void initState() {
    super.initState();
    if (widget.actId != null) {
      final a = actOf(_data, widget.actId);
      _name.text = '${a['n']}';
      _icon = '${a['i'] ?? 'dot'}';
      _color = '${a['c'] ?? _color}';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickColor() async {
    final t = context.tokens;
    final c = await showAppModal<String>(
      context: context,
      title: 'Rang',
      flexChild: true,
      child: Builder(
        builder: (ctx) => SingleChildScrollView(
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final c in kTbPalette)
                GestureDetector(
                  onTap: () => Navigator.of(ctx).pop(c),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: hexColor(c),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: c.toLowerCase() == _color.toLowerCase() ? t.tx : Colors.transparent,
                        width: 3,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (c != null && mounted) setState(() => _color = c);
  }

  Future<void> _pickSticker() async {
    final t = context.tokens;
    final k = await showAppModal<String>(
      context: context,
      title: 'Stiker',
      flexChild: true,
      child: Builder(
        builder: (ctx) {
          Widget cell(String key) => GestureDetector(
                onTap: () => Navigator.of(ctx).pop(key),
                child: Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: key == _icon ? t.wsel : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: key == _icon ? t.ac : Colors.transparent),
                  ),
                  child: TbSticker(icon: key, color: t.tx, size: 26),
                ),
              );
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final cat in kTbStickerCats) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 10, 0, 6),
                    child: Text(cat.$1,
                        style: TextStyle(color: t.mu, fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final key in (cat.$2 == null
                          ? kTbIcons.keys.toList()
                          : cat.$2!.split(' ').where((e) => e.isNotEmpty).toList()))
                        cell(key),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
    if (k != null && mounted) setState(() => _icon = k);
  }

  Future<void> _save() async {
    final n = _name.text.trim();
    if (n.isEmpty) {
      setState(() => _err = 'Faoliyat nomini kiriting');
      return;
    }
    var id = widget.actId;
    id ??= newUid();
    final isNew = widget.actId == null;
    await ref.read(unifiedStoreProvider).mutateData((d) {
      final acts = d['acts'] as List;
      if (!isNew) {
        for (final a in acts) {
          if (a is Map && a['id'] == id) {
            a['n'] = n;
            a['i'] = _icon;
            a['c'] = _color;
          }
        }
      } else {
        acts.add({'id': id, 'n': n, 'i': _icon, 'c': _color});
      }
    });
    if (mounted) Navigator.of(context).pop(id);
  }

  Future<void> _delete() async {
    final id = widget.actId;
    final used = ((_data['blocks'] as List?) ?? const []).any((b) => b is Map && b['a'] == id);
    if (used) {
      setState(() => _err = 'Bu faoliyat bloklarda ishlatilgan. Avval o’sha bloklarni o’chiring');
      return;
    }
    if (!await confirmDelete(context, 'Faoliyat o’chirilsinmi?')) return;
    await ref.read(unifiedStoreProvider).mutateData((d) {
      (d['acts'] as List).removeWhere((a) => a is Map && a['id'] == id);
    });
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: ActPill(
                    name: _name.text.trim().isEmpty ? 'Nomi' : _name.text.trim(),
                    icon: _icon,
                    color: hexColor(_color),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _name,
                  autofocus: widget.actId == null,
                  style: TextStyle(color: t.tx),
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(hintText: 'Faoliyat nomi'),
                ),
                _label(t, 'Rang'),
                OutlinedButton.icon(
                  onPressed: _pickColor,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: t.tx,
                    side: BorderSide(color: t.bd),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(color: hexColor(_color), shape: BoxShape.circle),
                  ),
                  label: const Text('Rangni o’zgartirish'),
                ),
                _label(t, 'Stiker'),
                OutlinedButton.icon(
                  onPressed: _pickSticker,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: t.tx,
                    side: BorderSide(color: t.bd),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: TbSticker(icon: _icon, color: t.tx, size: 24),
                  label: const Text('Stikerni o’zgartirish'),
                ),
                if (_err.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(_err, style: TextStyle(color: t.rd, fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: t.ac,
            foregroundColor: t.onAc,
            padding: const EdgeInsets.symmetric(vertical: 15),
          ),
          onPressed: _save,
          child: const Text('Saqlash', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        ),
        if (widget.actId != null)
          TextButton(
            onPressed: _delete,
            child: Text('Faoliyatni o’chirish', style: TextStyle(color: t.rd, fontWeight: FontWeight.w700)),
          ),
      ],
    );
  }
}

// ===========================================================================
// Takrorlash oynasi
// ===========================================================================

class _RpPick {
  final Map<String, dynamic>? rp;
  const _RpPick(this.rp);
}

class _RepeatEditor extends StatefulWidget {
  final Map<String, dynamic>? initial;
  final String start;
  const _RepeatEditor({required this.initial, required this.start});

  @override
  State<_RepeatEditor> createState() => _RepeatEditorState();
}

class _RepeatEditorState extends State<_RepeatEditor> {
  late Map<String, dynamic> _r;

  int get _startDow {
    try {
      return jsDay(pk(widget.start));
    } catch (_) {
      return 1;
    }
  }

  @override
  void initState() {
    super.initState();
    _r = widget.initial != null
        ? rpClone(widget.initial!)
        : {
            't': 'none',
            'n': 1,
            'wd': [_startDow],
            'mo': 'num',
            'lim': {'t': 'none', 'v': ''},
          };
    if ((_r['wd'] as List).isEmpty) _r['wd'] = [_startDow];
    _r['mo'] ??= 'num';
  }

  int get _n => math.max(1, asInt(_r['n'], 1));

  void _sel(String t) {
    if (_r['t'] == t) return;
    setState(() {
      _r['t'] = t;
      _r['n'] = 1;
      if (t == 'week' && (_r['wd'] as List).isEmpty) _r['wd'] = [_startDow];
    });
  }

  void _step(int d) => setState(() => _r['n'] = math.max(1, math.min(999, _n + d)));

  Future<void> _typeN() async {
    final c = TextEditingController(text: '$_n');
    final v = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Necha marta oralig’ida?'),
        content: TextField(controller: c, keyboardType: TextInputType.number, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Bekor')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(c.text.trim())),
            child: const Text('Saqlash'),
          ),
        ],
      ),
    );
    if (v != null && v > 0 && v < 1000) setState(() => _r['n'] = v);
  }

  void _toggleWd(int d) {
    final wd = (_r['wd'] as List).cast<int>();
    setState(() {
      if (wd.contains(d)) {
        if (wd.length > 1) wd.remove(d);
      } else {
        wd.add(d);
      }
    });
  }

  Future<void> _limit() async {
    final l = Map<String, dynamic>.from(_r['lim'] as Map);
    var type = '${l['t']}';
    var date = type == 'date' ? '${l['v']}' : '';
    final cnt = TextEditingController(text: type == 'count' ? '${l['v']}' : '');
    final res = await showAppModal<Map<String, dynamic>>(
      context: context,
      title: 'Limit',
      child: StatefulBuilder(
        builder: (ctx, setS) {
          final t = ctx.tokens;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: t.bg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: t.bd),
                ),
                child: DropdownButton<String>(
                  value: type,
                  isExpanded: true,
                  underline: const SizedBox(),
                  dropdownColor: t.card,
                  style: TextStyle(color: t.tx, fontSize: 16),
                  items: const [
                    DropdownMenuItem(value: 'none', child: Text('Cheklovsiz')),
                    DropdownMenuItem(value: 'date', child: Text('Sanagacha')),
                    DropdownMenuItem(value: 'count', child: Text('Necha marta')),
                  ],
                  onChanged: (v) => setS(() => type = v ?? 'none'),
                ),
              ),
              if (type == 'date') ...[
                const SizedBox(height: 10),
                _pickBox(t, date.isEmpty ? 'Sanani tanlang' : date, () async {
                  final v = await _pickDate(ctx, date.isEmpty ? widget.start : date);
                  if (v != null) setS(() => date = v);
                }),
              ],
              if (type == 'count') ...[
                const SizedBox(height: 10),
                TextField(
                  controller: cnt,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: t.tx),
                  decoration: const InputDecoration(hintText: '5'),
                ),
              ],
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: t.ac,
                  foregroundColor: t.onAc,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                onPressed: () {
                  Map<String, dynamic> out;
                  if (type == 'date' && date.isNotEmpty) {
                    out = {'t': 'date', 'v': date};
                  } else if (type == 'count') {
                    out = {'t': 'count', 'v': int.tryParse(cnt.text.trim()) ?? 1};
                  } else {
                    out = {'t': 'none', 'v': ''};
                  }
                  Navigator.of(ctx).pop(out);
                },
                child: const Text('Saqlash'),
              ),
            ],
          );
        },
      ),
    );
    if (res != null && mounted) setState(() => _r['lim'] = res);
  }

  /// Asl `okRp`.
  Map<String, dynamic>? _finish() {
    if (_r['t'] == 'none') return null;
    final r = rpClone(_r);
    r['n'] = math.max(1, math.min(999, asInt(r['n'], 1)));
    final lim = Map<String, dynamic>.from(r['lim'] as Map);
    if (lim['t'] == 'count') {
      lim['v'] = math.max(1, math.min(999, asInt(lim['v'], 1)));
    } else if (lim['t'] == 'date') {
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch('${lim['v'] ?? ''}')) {
        lim['t'] = 'none';
        lim['v'] = '';
      }
    } else {
      lim['t'] = 'none';
      lim['v'] = '';
    }
    r['lim'] = lim;
    if (r['t'] != 'week') r['wd'] = <int>[];
    if (r['t'] != 'month') r['mo'] = 'num';
    return r;
  }

  Widget _row(AppTokens t, String type, String title) {
    final on = _r['t'] == type;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => _sel(type),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Icon(on ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                    color: on ? t.ac : t.mu),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(title, style: TextStyle(color: t.tx, fontSize: 16, fontWeight: FontWeight.w700)),
                ),
                if (on && type != 'none') ...[
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: _typeN,
                    icon: Icon(Icons.keyboard_outlined, color: t.mu),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _step(-1),
                    icon: Icon(Icons.remove_rounded, color: t.tx),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _step(1),
                    icon: Icon(Icons.add_rounded, color: t.tx),
                  ),
                ] else if (type != 'none')
                  Text('▾', style: TextStyle(color: t.mu)),
              ],
            ),
          ),
        ),
        if (on && type != 'none') _body(t, type),
      ],
    );
  }

  Widget _body(AppTokens t, String type) {
    final wd = (_r['wd'] as List).cast<int>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(36, 0, 0, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (type == 'week')
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final d in kRpWeekOrder)
                  ChoiceChip(
                    label: Text(kWeekShort[d]),
                    selected: wd.contains(d),
                    showCheckmark: false,
                    selectedColor: t.ac,
                    backgroundColor: t.bg,
                    side: BorderSide(color: wd.contains(d) ? Colors.transparent : t.bd),
                    labelStyle: TextStyle(
                      color: wd.contains(d) ? t.onAc : t.tx,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) => _toggleWd(d),
                  ),
              ],
            ),
          if (type == 'month') ...[
            Text('Qachon', style: TextStyle(color: t.mu, fontSize: 12.5)),
            DropdownButton<String>(
              value: '${_r['mo']}',
              isExpanded: true,
              dropdownColor: t.card,
              style: TextStyle(color: t.tx, fontSize: 16),
              items: const [
                DropdownMenuItem(value: 'num', child: Text('Bir xil sana raqami')),
                DropdownMenuItem(value: 'dow', child: Text('Bir xil hafta kuni')),
                DropdownMenuItem(value: 'last', child: Text('Oyning oxirgi kuni')),
              ],
              onChanged: (v) => setState(() => _r['mo'] = v ?? 'num'),
            ),
          ],
          const SizedBox(height: 4),
          InkWell(
            onTap: _limit,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Text('Limit', style: TextStyle(color: t.mu, fontSize: 12.5)),
                  const SizedBox(width: 12),
                  Expanded(child: Text(limTxt(_r['lim']), style: TextStyle(color: t.tx, fontSize: 15))),
                  Icon(Icons.chevron_right_rounded, color: t.mu),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _row(t, 'none', 'Takrorlanmasin'),
                for (final ty in const ['day', 'week', 'month', 'year'])
                  _row(
                    t,
                    ty,
                    rpNm(ty, _r['t'] == ty ? _n : 1) +
                        (ty == 'week' && _r['t'] == 'week' ? ' (${rpWdTxt(_r)})' : ''),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: t.ac,
            foregroundColor: t.onAc,
            padding: const EdgeInsets.symmetric(vertical: 15),
          ),
          onPressed: () => Navigator.of(context).pop(_RpPick(_finish())),
          child: const Text('Saqlash', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        ),
      ],
    );
  }
}
