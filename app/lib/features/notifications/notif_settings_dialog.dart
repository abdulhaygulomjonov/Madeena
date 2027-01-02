part of 'notif_settings_screen.dart';

class _MemoResult {
  final Memo? memo;
  final bool delete;
  const _MemoResult.save(Memo m)
      : memo = m,
        delete = false;
  const _MemoResult.remove()
      : memo = null,
        delete = true;
}

/// Maxsus bildirishnomani yaratish / tahrirlash oynasi.
class _MemoDialog extends StatefulWidget {
  final Memo? initial;
  const _MemoDialog({this.initial});

  @override
  State<_MemoDialog> createState() => _MemoDialogState();
}

class _MemoDialogState extends State<_MemoDialog> {
  late final TextEditingController _text;
  late final TextEditingController _step;
  late List<String> _times;
  var _from = const TimeOfDay(hour: 8, minute: 0);
  var _to = const TimeOfDay(hour: 20, minute: 0);
  bool _showAll = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.initial?.text ?? '');
    _step = TextEditingController(text: '60');
    _times = [...?widget.initial?.times];
  }

  @override
  void dispose() {
    _text.dispose();
    _step.dispose();
    super.dispose();
  }

  String _fmt(TimeOfDay x) => '${x.hour.toString().padLeft(2, '0')}:${x.minute.toString().padLeft(2, '0')}';

  Future<TimeOfDay?> _pick(TimeOfDay init) => showTimePicker(
        context: context,
        initialTime: init,
        builder: (c, w) => MediaQuery(
          data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
          child: w!,
        ),
      );

  void _add(Iterable<String> v) => setState(() {
        _times = {..._times, ...v}.toList()..sort();
        if (_times.length > kMemoMaxTimes) _times = _times.take(kMemoMaxTimes).toList();
        _error = null;
      });

  void _save() {
    if (_text.text.trim().isEmpty) return setState(() => _error = 'Matnni yozing');
    if (_times.isEmpty) return setState(() => _error = 'Kamida bitta vaqt qo’shing');
    Navigator.pop(context, _MemoResult.save(Memo(id: 0, text: _text.text.trim(), times: _times)));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final big = _times.length > 50 && !_showAll;
    final shown = big ? _times.take(12).toList() : _times;
    Widget small(String label, VoidCallback onTap, {bool filled = false}) => OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            foregroundColor: filled ? t.onAc : t.ac,
            backgroundColor: filled ? t.ac : null,
            side: BorderSide(color: t.ac),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
        );
    return Dialog(
      backgroundColor: t.card,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(UiStr.sMaxsusBildirishnoma, style: TextStyle(color: t.tx, fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              minLines: 3,
              maxLines: 6,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(color: t.tx, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                labelText: UiStr.sMatn,
                hintText: UiStr.sMasalanEyNafsOlim,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
            const SizedBox(height: 8),
            Text(UiStr.sVaqtlar, style: TextStyle(color: t.tx, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            small('+ Vaqt qo’shish', () async {
              final v = await _pick(TimeOfDay.now());
              if (mounted && v != null) _add([_fmt(v)]);
            }),
            const SizedBox(height: 12),
            Text(UiStr.sOraliqBoyichaToldirish, style: TextStyle(color: t.tx, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                  child: small('dan ${_fmt(_from)}', () async {
                final v = await _pick(_from);
                if (mounted && v != null) setState(() => _from = v);
              })),
              const SizedBox(width: 6),
              Expanded(
                  child: small('gacha ${_fmt(_to)}', () async {
                final v = await _pick(_to);
                if (mounted && v != null) setState(() => _to = v);
              })),
              const SizedBox(width: 6),
              SizedBox(
                width: 76,
                child: TextField(
                  controller: _step,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  maxLength: 4,
                  decoration: InputDecoration(
                    labelText: UiStr.sDaq,
                    counterText: '',
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            small('Oraliqni qo’shish', () {
              final st = int.tryParse(_step.text) ?? 0;
              final a = _from.hour * 60 + _from.minute, b = _to.hour * 60 + _to.minute;
              if (st <= 0) return setState(() => _error = 'Qadamni (daqiqa) kiriting');
              if (b < a) return setState(() => _error = 'Tugash vaqti boshlanishdan keyin bo’lsin');
              _add(memoRange(a, b, st));
            }),
            const SizedBox(height: 12),
            if (_times.isEmpty)
              Text(UiStr.sHaliVaqtQoshilmagan, style: TextStyle(color: t.mu, fontSize: 13))
            else
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final x in shown)
                  InputChip(
                    label: Text(x, style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                    backgroundColor: t.bd,
                    onDeleted: () => setState(() => _times.remove(x)),
                  ),
              ]),
            if (big)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(children: [
                  Expanded(
                      child: Text('… jami ${_times.length} ta vaqt (${_times.length - 12} tasi yashirilgan)',
                          style: TextStyle(color: t.mu, fontSize: 12))),
                  TextButton(onPressed: () => setState(() => _showAll = true), child: const Text(UiStr.sHammasi)),
                ]),
              )
            else if (_times.length > 50)
              TextButton(onPressed: () => setState(() => _showAll = false), child: const Text(UiStr.sYashirish)),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: const TextStyle(color: Color(0xFFD64545), fontWeight: FontWeight.w700)),
              ),
            const SizedBox(height: 14),
            small('Saqlash', _save, filled: true),
            if (widget.initial != null) ...[
              const SizedBox(height: 6),
              small('O’chirish', () => Navigator.pop(context, const _MemoResult.remove())),
            ],
            const SizedBox(height: 6),
            small('Bekor', () => Navigator.pop(context)),
          ]),
        ),
      ),
    );
  }
}
