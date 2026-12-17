part of 'time_block_view.dart';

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
      title: UiStr.sYangiFaoliyat,
      flexChild: true,
      child: const _ActEditor(actId: null),
    );
    if (id != null && mounted) setState(() => _act = id);
  }

  Future<void> _pickRepeat() async {
    final res = await showAppModal<_RpPick>(
      context: context,
      title: UiStr.sTakrorlash,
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
                      child: const Text(UiStr.sYangi),
                    ),
                  ],
                ),
                _label(t, 'Sana'),
                _pickBox(t, _date, () async {
                  final v = await _pickDate(context, _date);
                  if (mounted && v != null) setState(() => _date = v);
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
                            if (mounted && v != null) setState(() => _s = v);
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
                            if (mounted && v != null) setState(() => _e = v);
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
                  decoration: const InputDecoration(hintText: UiStr.sSarlavhaIxtiyoriy),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _desc,
                  minLines: 2,
                  maxLines: 4,
                  style: TextStyle(color: t.tx),
                  decoration: const InputDecoration(hintText: UiStr.sIzohIxtiyoriy),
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
          child: const Text(UiStr.sSaqlash, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        ),
        if (widget.blockId != null)
          TextButton(
            onPressed: _delete,
            child: Text(UiStr.sBlokniOchirish, style: TextStyle(color: t.rd, fontWeight: FontWeight.w700)),
          ),
      ],
    );
  }
}
