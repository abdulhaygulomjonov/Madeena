part of 'time_block_view.dart';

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
      title: UiStr.sRang,
      flexChild: true,
      child: Builder(
        builder: (ctx) => SingleChildScrollView(
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final c in kTbPalette)
                Tappable(
                  label: '${UiStr.sRang} ${kTbPalette.indexOf(c) + 1}',
                  selected: c.toLowerCase() == _color.toLowerCase(),
                  onTap: () => Navigator.of(ctx).pop(c),
                  child: Container(
                    width: 48,
                    height: 48,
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
      title: UiStr.sStiker,
      flexChild: true,
      child: Builder(
        builder: (ctx) {
          Widget cell(String key) => Tappable(
                label: '${UiStr.sStiker} $key',
                selected: key == _icon,
                onTap: () => Navigator.of(ctx).pop(key),
                child: Container(
                  width: 48,
                  height: 48,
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
                  decoration: const InputDecoration(hintText: UiStr.sFaoliyatNomi),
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
                  label: const Text(UiStr.sRangniOzgartirish),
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
                  label: const Text(UiStr.sStikerniOzgartirish),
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
        if (widget.actId != null)
          TextButton(
            onPressed: _delete,
            child: Text(UiStr.sFaoliyatniOchirish, style: TextStyle(color: t.rd, fontWeight: FontWeight.w700)),
          ),
      ],
    );
  }
}
