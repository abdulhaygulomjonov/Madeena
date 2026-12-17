part of 'time_block_view.dart';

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
    } catch (caughtError, caughtStack) {
      AppLog.error(caughtError, caughtStack, 'time_block_view');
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
    try {
      final v = await showDialog<int>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text(UiStr.sNechaMartaOraligida),
          content: TextField(controller: c, keyboardType: TextInputType.number, autofocus: true),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text(UiStr.sBekor)),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, int.tryParse(c.text.trim())),
              child: const Text(UiStr.sSaqlash),
            ),
          ],
        ),
      );
      if (mounted && v != null && v > 0 && v < 1000) setState(() => _r['n'] = v);
    } finally {
      c.dispose();
    }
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
    final Map<String, dynamic>? res;
    try {
      res = await showAppModal<Map<String, dynamic>>(
      context: context,
      title: UiStr.sLimit,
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
                    DropdownMenuItem(value: 'none', child: Text(UiStr.sCheklovsiz)),
                    DropdownMenuItem(value: 'date', child: Text(UiStr.sSanagacha)),
                    DropdownMenuItem(value: 'count', child: Text(UiStr.sNechaMarta)),
                  ],
                  onChanged: (v) => setS(() => type = v ?? 'none'),
                ),
              ),
              if (type == 'date') ...[
                const SizedBox(height: 10),
                _pickBox(t, date.isEmpty ? 'Sanani tanlang' : date, () async {
                  final v = await _pickDate(ctx, date.isEmpty ? widget.start : date);
                  if (ctx.mounted && v != null) setS(() => date = v);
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
                child: const Text(UiStr.sSaqlash),
              ),
            ],
          );
        },
      ),
    );
    } finally {
      cnt.dispose();
    }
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
                  IconButton(tooltip: UiStr.a11yQolda, 
                    visualDensity: VisualDensity.compact,
                    onPressed: _typeN,
                    icon: Icon(Icons.keyboard_outlined, color: t.mu),
                  ),
                  IconButton(tooltip: UiStr.a11yKamaytirish, 
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _step(-1),
                    icon: Icon(Icons.remove_rounded, color: t.tx),
                  ),
                  IconButton(tooltip: UiStr.a11yKopaytirish, 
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
            Text(UiStr.sQachon, style: TextStyle(color: t.mu, fontSize: 12.5)),
            DropdownButton<String>(
              value: '${_r['mo']}',
              isExpanded: true,
              dropdownColor: t.card,
              style: TextStyle(color: t.tx, fontSize: 16),
              items: const [
                DropdownMenuItem(value: 'num', child: Text(UiStr.sBirXilSanaRaqami)),
                DropdownMenuItem(value: 'dow', child: Text(UiStr.sBirXilHaftaKuni)),
                DropdownMenuItem(value: 'last', child: Text(UiStr.sOyningOxirgiKuni)),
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
                  Text(UiStr.sLimit, style: TextStyle(color: t.mu, fontSize: 12.5)),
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
          child: const Text(UiStr.sSaqlash, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        ),
      ],
    );
  }
}
