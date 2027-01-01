// Fokus: "Boshlash" oynasi.
part of 'focus_screen.dart';

/// "Boshlash" bosilganda ochiladi: nom, vaqt taqsimoti, daraxt va orol tanlash, keyin Boshlash.
class _SetupView extends ConsumerStatefulWidget {
  final Widget Function(FocusStore f, List<int> counts, {bool pick}) onTreeGrid;
  const _SetupView({super.key, required this.onTreeGrid});

  @override
  ConsumerState<_SetupView> createState() => _SetupViewState();
}

class _SetupViewState extends ConsumerState<_SetupView> {
  late final TextEditingController _name;
  final TextEditingController _note = TextEditingController();
  late final TextEditingController _focusCtl;
  late final TextEditingController _breakCtl;
  late int _len;
  late int _brk;
  late bool _custom;
  late bool _sw;
  bool _edit = false;
  bool _nameError = false;

  @override
  void initState() {
    super.initState();
    final f = ref.read(focusProvider);
    final cur = f.task(f.selected);
    _name = TextEditingController(text: cur == null ? '' : cur.name);
    _len = f.len;
    _brk = f.breakLen;
    _sw = f.stopwatchMode;
    _custom = !_sw && (f.custom || !(const [25, 50].contains(f.len)));
    _focusCtl = TextEditingController(text: '$_len');
    _breakCtl = TextEditingController(text: '$_brk');
  }

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    _focusCtl.dispose();
    _breakCtl.dispose();
    super.dispose();
  }

  void _preset(int m, int b) => setState(() {
        _len = m;
        _brk = b;
        _custom = false;
        _sw = false;
        _focusCtl.text = '$m';
        _breakCtl.text = '$b';
      });

  void _start(FocusStore f) {
    // Nomsiz seans boshlanmaydi.
    if (_name.text.trim().isEmpty) {
      setState(() => _nameError = true);
      return;
    }
    var m = _len, b = _brk;
    if (_custom && !_sw) {
      m = (int.tryParse(_focusCtl.text) ?? _len).clamp(5, 180);
      b = (int.tryParse(_breakCtl.text) ?? _brk).clamp(1, 60);
    }
    if (_sw) {
      f.setStopwatchMode(true);
    } else {
      f.setLength(m, b, isCustom: _custom);
    }
    final n = _name.text.trim();
    String? id;
    if (n.isNotEmpty) {
      for (final t in f.tasks) {
        if (t.name.toLowerCase() == n.toLowerCase()) id = '${t.id}';
      }
      id ??= f.addTask(n);
    }
    f.select(id);
    if (_sw) {
      f.startStopwatch(taskId: id, note: _note.text);
    } else {
      f.start(m, taskId: id, note: _note.text);
    }
  }

  /// Tahrirlash rejimidagi vazifa nomi: nomini o'zgartirish va ro'yxatdan o'chirish.
  Widget _editChip(AppTokens t, FocusStore f, FocusTask task) {
    final id = '${task.id}', name = task.name;
    Widget btn(IconData icon, String label, VoidCallback onTap) => Tappable(
          label: label,
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(width: 48, height: 48, child: Icon(icon, size: 20, color: t.mu)),
        );
    return Container(
      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width - 32),
      padding: const EdgeInsets.only(left: 16, right: 4),
      decoration: BoxDecoration(color: t.card, borderRadius: BorderRadius.circular(99), border: Border.all(color: t.bd)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
            child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(name, style: TextStyle(color: t.tx, fontSize: 15, fontWeight: FontWeight.w600)),
        )),
        btn(Icons.edit_outlined, UiStr.a11yTahrirlash, () => _rename(f, id, name)),
        btn(Icons.close_rounded, UiStr.a11yOchirish, () => _delete(f, id, name)),
      ]),
    );
  }

  Future<void> _rename(FocusStore f, String id, String old) async {
    final n = await askText(context, 'Nomini o’zgartirish', 'Saqlash', initial: old);
    if (n == null || n == old || !mounted) return;
    final dup = f.tasks.any((x) => x.id != id && x.name.toLowerCase() == n.toLowerCase());
    if (dup) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text(UiStr.sBundayNomAllaqachonBor)));
      return;
    }
    f.renameTask(id, n);
    if (_name.text.trim().toLowerCase() == old.toLowerCase()) setState(() => _name.text = n);
  }

  void _delete(FocusStore f, String id, String name) {
    showFocusDialog<void>(context, (ctx) {
      return Column(mainAxisSize: MainAxisSize.min, children: [
        dialogTitle('“$name” o’chirilsinmi?'),
        const Text(UiStr.sFaqatRoyxatdanOchadiMavjud, textAlign: TextAlign.center),
        FocusButton('O’chirish', onTap: () {
          f.deleteTask(id);
          if (_name.text.trim().toLowerCase() == name.toLowerCase()) setState(() => _name.clear());
          Navigator.pop(ctx);
        }),
        FocusButton('Bekor qilish', kind: BtnKind.outline, onTap: () => Navigator.pop(ctx)),
      ]);
    });
  }

  Widget _label(AppTokens t, String s) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 6),
        child: Text(s, style: TextStyle(color: t.tx, fontSize: 16, fontWeight: FontWeight.w800)),
      );

  Widget _numField(AppTokens t, TextEditingController c, String label) => Expanded(
        child: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 3,
          style: TextStyle(color: t.tx, fontWeight: FontWeight.w700),
          decoration: InputDecoration(
            labelText: label,
            counterText: '',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final f = ref.watch(focusProvider);
    final t = context.tokens;
    final isl = kFocusIslands[f.island];
    final width = MediaQuery.sizeOf(context).width;
    final recent = f.tasks.reversed.take(_edit ? 200 : 6).toList();
    final random = f.chosenTree == null;
    final sessionCounts = List.filled(6, 0);
    for (final s in f.sessions) {
      sessionCounts[f.speciesOf(s)]++;
    }

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(16, 4, 16, 108 + MediaQuery.paddingOf(context).bottom),
      children: [
        Row(children: [
          Material(
            color: Colors.transparent,
            shape: CircleBorder(side: BorderSide(color: t.bd, width: 1.5)),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: f.back,
              child: SizedBox.square(
                dimension: 44,
                child: Center(
                    child: Text('←',
                        semanticsLabel: UiStr.a11yOrqaga,
                        style: TextStyle(color: t.tx, fontSize: 17, fontWeight: FontWeight.w700))),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(UiStr.sYangiSeans, style: TextStyle(color: t.tx, fontSize: 20, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 10),

        // ---- Nom ----
        Row(children: [
          Expanded(child: _label(t, 'Nom')),
          if (f.tasks.isNotEmpty)
            Tappable(
              onTap: () => setState(() => _edit = !_edit),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 16, 4, 16),
                child: Text(_edit ? 'Tayyor' : '✎ Tahrirlash',
                    style: TextStyle(color: t.ac, fontSize: 14, fontWeight: FontWeight.w800)),
              ),
            ),
        ]),
        TextField(
          controller: _name,
          maxLength: 60,
          onChanged: (_) {
            if (_nameError) setState(() => _nameError = false);
          },
          textCapitalization: TextCapitalization.sentences,
          style: TextStyle(color: t.tx, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            hintText: UiStr.sNimaUstidaIshlaysiz,
            errorText: _nameError ? 'Seansni boshlash uchun nom kiriting' : null,
            counterText: '',
            filled: true,
            fillColor: t.card,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: t.bd)),
          ),
        ),
        if (recent.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final task in recent)
              if (_edit)
                _editChip(t, f, task)
              else
                FocusChip(task.name,
                    on: _name.text.trim().toLowerCase() == task.name.toLowerCase(),
                    onTap: () => setState(() => _name.text = task.name)),
          ]),
        ],
        const SizedBox(height: 12),
        TextField(
          controller: _note,
          maxLength: 300,
          minLines: 1,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          style: TextStyle(color: t.tx, fontWeight: FontWeight.w500),
          decoration: InputDecoration(
            hintText: UiStr.sIzohIxtiyoriy,
            counterText: '',
            filled: true,
            fillColor: t.card,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: t.bd)),
          ),
        ),
        const SizedBox(height: 14),

        // ---- Vaqt taqsimoti ----
        _label(t, 'Vaqt'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FocusChip('25 · 5', on: !_sw && !_custom && _len == 25, onTap: () => _preset(25, 5)),
          FocusChip('50 · 10', on: !_sw && !_custom && _len == 50, onTap: () => _preset(50, 10)),
          FocusChip('Maxsus', on: !_sw && _custom, onTap: () => setState(() {
                _custom = true;
                _sw = false;
              })),
          FocusChip('Sekundomer', on: _sw, onTap: () => setState(() {
                _sw = true;
                _custom = false;
              })),
        ]),
        const SizedBox(height: 6),
        Text(
            _sw
                ? 'Vaqt 0 dan sanaladi · istalgan paytda to’xtating (kamida 1 daqiqa)'
                : 'Fokus · tanaffus (daqiqa)',
            style: TextStyle(color: t.mu, fontSize: 13)),
        if (_custom && !_sw) ...[
          const SizedBox(height: 10),
          Row(children: [
            _numField(t, _focusCtl, 'Fokus (5–180)'),
            const SizedBox(width: 10),
            _numField(t, _breakCtl, 'Tanaffus (1–60)'),
          ]),
        ],
        const SizedBox(height: 14),

        // ---- Daraxt ----
        _label(t, 'Daraxt tanlang'),
        widget.onTreeGrid(f, sessionCounts, pick: true),
        FocusButton('Tasodifiy daraxt', kind: BtnKind.outline, selected: random, onTap: () => f.setTree(null)),
        const SizedBox(height: 14),

        // ---- Orol ----
        _label(t, 'Orol tanlang'),
        _IslandPicker(selected: f.island),
        const SizedBox(height: 22),

        // ---- Boshlash (Bismillahir Rohmanir Rohiym) ----
        Center(
          child: Tappable(
            onTap: () => _start(f),
            child: Container(
              width: min(340.0, width - 40),
              height: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [isl.c1, isl.c2]),
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 14, offset: Offset(0, 4))],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              // Har qanday ekran kengligida bitta qatorda: sig'masa shrift o'zi kichrayadi.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  UiStr.sBismillahirRohmanirRohiym,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(color: isl.onBtn, fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
