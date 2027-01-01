// Bir kutubxona ichidagi extension: protected a'zo chaqiruvi ataylab.
// ignore_for_file: invalid_use_of_protected_member
part of 'zikr_screen.dart';

extension _ZikrDialogs on _ZikrScreenState {
  Future<String?> _prompt({
    required String title,
    required String hint,
    required String initial,
    bool number = false,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => _PromptDialog(title: title, hint: hint, initial: initial, number: number),
    );
  }

  Future<bool> _confirm(String title, String text) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text(UiStr.sBekor)),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Ha')),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _pickTarget() async {
    final custom = !_ZikrScreenState._fixedTargets.contains(_target);
    final v = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Maqsad'),
        children: [
          for (final n in _ZikrScreenState._fixedTargets)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(n),
              child: Row(
                children: [
                  Expanded(child: Text('$n', style: const TextStyle(fontSize: 16))),
                  if (_target == n) const Icon(Icons.check),
                ],
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop(-1),
            child: Row(
              children: [
                Expanded(child: Text(custom ? 'Boshqa ($_target)' : 'Boshqa…', style: const TextStyle(fontSize: 16))),
                if (custom) const Icon(Icons.check),
              ],
            ),
          ),
        ],
      ),
    );
    if (v == null || !mounted) return;
    var n = v;
    if (v == -1) {
      final s = await _prompt(
        title: 'Boshqa maqsad',
        hint: 'Masalan: 500',
        initial: custom ? '$_target' : '',
        number: true,
      );
      if (!mounted) return;
      n = int.tryParse((s ?? '').trim()) ?? 0;
      if (n < 1 || n > 100000) return;
    }
    setState(() {
      _target = n;
      if (_count > _target) _count = 0;
    });
    _save();
  }

  Future<void> _resetTotal() async {
    final ok = await _confirm(
      'Jami hisobni nolga tushirish',
      'Jami va bugungi hisob nolga tushadi. Davom etasizmi?',
    );
    if (!ok || !mounted) return;
    setState(() {
      _total = 0;
      _today = 0;
      _day = _ZikrScreenState._dayKey();
    });
    final sp = ref.read(prefsStoreProvider);
    await sp.setString('zk-total', '0');
    // Global reset is a generation marker: other devices' old counters are
    // ignored when they reconnect, rather than being subtracted as negative deltas.
    await sp.setString('zk-reset-request', '${DateTime.now().millisecondsSinceEpoch}');
    await sp.setString('zk-pending', '0');
    await sp.setString('zk-per-own', '{}');
    await sp.setString('zk-per-pending', '{}');
    _save();
  }

  Future<void> _addZikr() async {
    final s = (await _prompt(title: 'Yangi zikr', hint: 'Zikr nomi', initial: ''))?.trim();
    if (s == null || s.isEmpty || !mounted) return;
    setState(() {
      if (!_list.contains(s)) _list = [..._list, s];
      if (_selected != s) _count = 0;
      _selected = s;
    });
    _save();
  }

  Future<void> _chipMenu(String name) async {
    final act = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
              child: Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Nomini tahrirlash'),
              onTap: () => Navigator.of(ctx).pop('edit'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded),
              title: Text(_list.length > 1 ? 'O’chirish' : 'O’chirib bo’lmaydi (oxirgi zikr)'),
              enabled: _list.length > 1,
              onTap: () => Navigator.of(ctx).pop('del'),
            ),
          ],
        ),
      ),
    );
    if (act == null || !mounted) return;
    if (act == 'edit') {
      final s = (await _prompt(title: 'Zikr nomi', hint: 'Zikr nomi', initial: name))?.trim();
      if (s == null || s.isEmpty || s == name || !mounted) return;
      if (_list.contains(s)) return;
      setState(() {
        _list = [for (final x in _list) x == name ? s : x];
        if (_selected == name) _selected = s;
      });
      _save();
    } else if (act == 'del') {
      final ok = await _confirm('Zikrni o’chirish', '"$name" ro’yxatdan o’chiriladi. Jami hisob o’zgarmaydi.');
      if (!ok || !mounted) return;
      setState(() {
        _list = _list.where((x) => x != name).toList();
        if (_selected == name) {
          _selected = _list.first;
          _count = 0;
        }
      });
      _save();
    }
  }
}
