import '../../core/widgets/tappable.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/app_log.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/prefs_store.dart';
import '../../app/l10n/strings_ui.dart';

class ZikrScreen extends ConsumerStatefulWidget {
  const ZikrScreen({super.key});

  @override
  ConsumerState<ZikrScreen> createState() => _ZikrScreenState();
}

class _ZikrScreenState extends ConsumerState<ZikrScreen> with WidgetsBindingObserver {
  StreamSubscription<dynamic>? _evSub;

  int _count = 0;
  int _total = 0;
  int _today = 0;
  int _target = 33;
  String _day = '';
  String _selected = 'Subhanalloh';
  List<String> _list = List<String>.from(_presets);

  static const _presets = [
    'Subhanalloh',
    'Alhamdulillah',
    'Allohu akbar',
    'Astag’firulloh',
    'Laa ilaaha illalloh',
  ];
  static const _fixedTargets = [33, 99, 100];

  static int _int(String? s, int d) => int.tryParse(s ?? '') ?? d;

  static String _dayKey() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  /// Kun almashgan bo'lsa "Bugun" hisobi nolga tushadi.
  void _rollDay() {
    final k = _dayKey();
    if (_day != k) {
      _day = k;
      _today = 0;
    }
  }

  @override
  void initState() {
    super.initState();
    final sp = ref.read(prefsStoreProvider);
    _total = _int(sp.getString('zk-total'), 0);
    _count = _int(sp.getString('zk-count'), 0);
    _target = _int(sp.getString('zk-target'), 33);
    if (_target < 1) _target = 33;
    _selected = sp.getString('zk-sel') ?? _selected;
    _day = sp.getString('zk-day') ?? '';
    _today = _int(sp.getString('zk-today'), 0);
    final raw = sp.getString('zk-list');
    if (raw != null && raw.isNotEmpty) {
      try {
        final d = jsonDecode(raw);
        if (d is List) {
          final l = d.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
          if (l.isNotEmpty) _list = l;
        }
      } catch (caughtError, caughtStack) {
        AppLog.error(caughtError, caughtStack, 'zikr_screen');
      }
    }
    if (!_list.contains(_selected)) {
      _selected = _list.first;
      _count = 0;
    }
    if (_count > _target) _count = 0;
    _rollDay();

    WidgetsBinding.instance.addObserver(this);
    _evSub = nativeEvents.listen((raw) {
      if (raw is Map && raw['type']?.toString() == 'zkPoll') _absorbNative();
    });
    _absorbNative();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _evSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _absorbNative();
  }

  /// Qora oynada (ovoz tugmasi x3) sanalgan zikrlarni shu yerga qo'shadi.
  Future<void> _absorbNative() async {
    final n = await ref.read(nativeChannelProvider).zkTake();
    if (n <= 0 || !mounted) return;
    _add(n);
  }

  /// [list] — ro'yxat o'zgarmagan bo'lsa yozilmaydi (sinxron kelgani bosilmasin).
  void _save({bool list = true}) {
    final sp = ref.read(prefsStoreProvider);
    sp.setString('zk-today', '$_today');
    sp.setString('zk-day', _day);
    sp.setString('zk-count', '$_count');
    sp.setString('zk-target', '$_target');
    sp.setString('zk-sel', _selected);
    if (list) sp.setString('zk-list', jsonEncode(_list));
  }

  void _add(int n) {
    setState(() {
      _rollDay();
      _count = (_count + n) % (_target + 1);
      // Sinxron jami sonni o'zgartirgan bo'lishi mumkin: diskdagisiga qo'shamiz.
      final sp = ref.read(prefsStoreProvider);
      _total = _int(sp.getString('zk-total'), _total) + n;
      sp.setString('zk-total', '$_total');
      _today += n;
    });
    _save(list: false);
  }

  void _tap() {
    if (ref.read(prefsProvider).vibe) {
      HapticFeedback.lightImpact();
    }
    _add(1);
  }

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
    final custom = !_fixedTargets.contains(_target);
    final v = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Maqsad'),
        children: [
          for (final n in _fixedTargets)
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
      _day = _dayKey();
    });
    ref.read(prefsStoreProvider).setString('zk-total', '0');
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

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final p in _list)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onLongPress: () => _chipMenu(p),
                      child: ChoiceChip(
                        label: Text(p),
                        selected: _selected == p,
                        selectedColor: t.ac,
                        labelStyle: TextStyle(
                          color: _selected == p ? t.onAc : t.tx,
                          fontWeight: FontWeight.w700,
                        ),
                        onSelected: (_) {
                          setState(() {
                            _selected = p;
                            _count = 0;
                          });
                          _save();
                        },
                      ),
                    ),
                  ),
                ActionChip(
                  avatar: Icon(Icons.add_rounded, color: t.ac),
                  label: Text('Qo’shish', style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                  onPressed: _addZikr,
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tahrirlash yoki o’chirish uchun zikr nomini bosib turing',
            style: TextStyle(color: t.mu, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              _StatPill(label: 'Bugun', value: '$_today'),
              _StatPill(
                label: UiStr.sJami,
                value: '$_total',
                icon: Icons.refresh_rounded,
                onTap: _resetTotal,
              ),
              _StatPill(label: UiStr.sMaqsad, value: '$_target', onTap: _pickTarget),
            ],
          ),
          const Spacer(),
          Semantics(
            button: true,
            label: StringsUz.a11yZikrSanash,
            child: GestureDetector(
              onTap: _tap,
              child: Container(
                width: 220,
                height: 220,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.card,
                  shape: BoxShape.circle,
                  border: Border.all(color: t.ac, width: 4),
                  boxShadow: t.cardShadow,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$_count',
                      style: TextStyle(
                        color: t.tx,
                        fontSize: 56,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Text(
                        _selected,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: t.mu, fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Spacer(),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  setState(() => _count = 0);
                  _save();
                },
                icon: Icon(Icons.refresh_rounded, color: t.ac),
                label: Text(UiStr.sNolgaTushirish, style: TextStyle(color: t.tx)),
              ),
              OutlinedButton(
                onPressed: _pickTarget,
                child: Text('Maqsad: $_target', style: TextStyle(color: t.tx)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  final IconData? icon;
  final VoidCallback? onTap;
  const _StatPill({required this.label, required this.value, this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: t.bd),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$label: $value', style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
          if (icon != null) ...[
            const SizedBox(width: 6),
            Icon(icon, size: 16, color: t.ac),
          ],
        ],
      ),
    );
    if (onTap == null) return pill;
    return Tappable(minTap: true, onTap: onTap, behavior: HitTestBehavior.opaque, child: pill);
  }
}

class _PromptDialog extends StatefulWidget {
  final String title;
  final String hint;
  final String initial;
  final bool number;
  const _PromptDialog({
    required this.title,
    required this.hint,
    required this.initial,
    required this.number,
  });

  @override
  State<_PromptDialog> createState() => _PromptDialogState();
}

class _PromptDialogState extends State<_PromptDialog> {
  late final TextEditingController _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _c,
        autofocus: true,
        keyboardType: widget.number ? TextInputType.number : TextInputType.text,
        inputFormatters: widget.number ? [FilteringTextInputFormatter.digitsOnly] : null,
        maxLength: widget.number ? 6 : 40,
        decoration: InputDecoration(hintText: widget.hint),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text(UiStr.sBekor)),
        FilledButton(onPressed: () => Navigator.of(context).pop(_c.text), child: const Text('Saqlash')),
      ],
    );
  }
}
