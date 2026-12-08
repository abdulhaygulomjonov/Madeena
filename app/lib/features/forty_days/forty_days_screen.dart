import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/storage/unified_store.dart';

class FortyDaysScreen extends ConsumerStatefulWidget {
  const FortyDaysScreen({super.key});

  @override
  ConsumerState<FortyDaysScreen> createState() => _FortyDaysScreenState();
}

class _FortyDaysScreenState extends ConsumerState<FortyDaysScreen> {
  bool _muslima = false;
  int _pillar = 0; // 0: Tana, 1: Ruh, 2: Din
  bool _overall = false; // false: Bugun, true: Umumiy
  double _rotY = 0.0;
  double _fontSize = 14.0;
  bool _loaded = false;
  Map<String, dynamic> _f40 = {};

  static const _pillars = ['Tana', 'Ruh', 'Din'];
  static const _pillarKeys = ['tana', 'ruh', 'din'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = ref.read(unifiedStoreProvider);
    await store.ensureLoaded();
    final g = store.getLs('tracker-f40g');
    final p = int.tryParse(store.getLs('tracker-f40p') ?? '');
    final c = store.getLs('tracker-f40c');
    final n = double.tryParse(store.getLs('tracker-f40n') ?? '');
    final rawF40 = store.getData('f40');
    if (!mounted) return;
    setState(() {
      _muslima = g == 'f' || g == '1';
      if (p != null && p >= 0 && p < 3) _pillar = p;
      _overall = c == '1' || c == 'all';
      if (n != null && n >= 10 && n <= 22) _fontSize = n;
      _f40 = rawF40 is Map ? Map<String, dynamic>.from(rawF40) : <String, dynamic>{};
      _loaded = true;
    });
  }

  Future<void> _saveLs(String k, String v) => ref.read(unifiedStoreProvider).setLs(k, v);

  Future<void> _saveF40() => ref.read(unifiedStoreProvider).setData('f40', _f40);

  String _todayKey() {
    final d = DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  List<Map<String, dynamic>> _itemsForPillar(String pk) {
    final itemsMap = (_f40['items'] as Map?) ?? const {};
    final list = (itemsMap[pk] as List?) ?? const [];
    return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  bool _isDone(String itemId, String dayKey) {
    final d = (_f40['d'] as Map?) ?? const {};
    final day = (d[dayKey] as Map?) ?? const {};
    return day[itemId] == true || day[itemId] == 1;
  }

  Future<void> _toggleDone(String itemId) async {
    final dayKey = _todayKey();
    final d = Map<String, dynamic>.from((_f40['d'] as Map?) ?? const {});
    final day = Map<String, dynamic>.from((d[dayKey] as Map?) ?? const {});
    final cur = day[itemId] == true || day[itemId] == 1;
    if (cur) {
      day.remove(itemId);
    } else {
      day[itemId] = 1;
    }
    d[dayKey] = day;
    setState(() => _f40['d'] = d);
    await _saveF40();
  }

  Future<void> _addItem() async {
    final ctrl = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${_pillars[_pillar]} — yangi amal'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Amal nomi…'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text(StringsUz.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text(StringsUz.save)),
        ],
      ),
    );
    if (title == null || title.isEmpty) return;
    final pk = _pillarKeys[_pillar];
    final itemsMap = Map<String, dynamic>.from((_f40['items'] as Map?) ?? const {});
    final list = List<dynamic>.from((itemsMap[pk] as List?) ?? const []);
    list.add({'id': '${DateTime.now().millisecondsSinceEpoch}', 'n': title});
    itemsMap[pk] = list;
    setState(() => _f40['items'] = itemsMap);
    await _saveF40();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final pk = _pillarKeys[_pillar];
    final items = _itemsForPillar(pk);
    final tk = _todayKey();
    final doneCount = items.where((it) => _isDone('${it['id']}', tk)).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 108),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: t.card,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: t.bd),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SegBtn(
                    label: 'Muslim',
                    selected: !_muslima,
                    onTap: () {
                      setState(() => _muslima = false);
                      _saveLs('tracker-f40g', 'm');
                    },
                  ),
                  _SegBtn(
                    label: 'Muslima',
                    selected: _muslima,
                    onTap: () {
                      setState(() => _muslima = true);
                      _saveLs('tracker-f40g', 'f');
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: () {
                setState(() => _fontSize = (_fontSize - 1).clamp(10, 22));
                _saveLs('tracker-f40n', '${_fontSize.toInt()}');
              },
              icon: Text('A−', style: TextStyle(color: t.tx, fontWeight: FontWeight.w800)),
            ),
            Text('${_fontSize.toInt()}', style: TextStyle(color: t.mu, fontSize: 12)),
            IconButton(
              onPressed: () {
                setState(() => _fontSize = (_fontSize + 1).clamp(10, 22));
                _saveLs('tracker-f40n', '${_fontSize.toInt()}');
              },
              icon: Text('A+', style: TextStyle(color: t.tx, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Center(
          child: Text(
            'SALOMATLIK · 40 KUNLIK',
            style: TextStyle(
              color: t.mu,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.0,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: List.generate(_pillars.length, (i) {
            final sel = _pillar == i;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(left: i == 0 ? 0 : 8),
                child: GestureDetector(
                  onTap: () {
                    setState(() => _pillar = i);
                    _saveLs('tracker-f40p', '$i');
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: sel ? const Color(0xFF1BB36B) : t.card,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: sel ? Colors.transparent : t.bd),
                    ),
                    child: Text(
                      _pillars[i],
                      style: TextStyle(
                        color: sel ? Colors.white : t.tx,
                        fontSize: _fontSize,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 14),
        GestureDetector(
          onHorizontalDragUpdate: (d) {
            setState(() => _rotY += d.delta.dx * 0.015);
          },
          child: Container(
            height: 280,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: t.bd),
            ),
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.001)
                ..rotateY(_rotY),
              child: Icon(
                _muslima ? Icons.accessibility_new_rounded : Icons.accessibility_rounded,
                size: 200,
                color: const Color(0xFF1BB36B).withValues(alpha: 0.25),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: t.bd),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _SegBtn(
                  label: StringsUz.today,
                  selected: !_overall,
                  onTap: () {
                    setState(() => _overall = false);
                    _saveLs('tracker-f40c', '0');
                  },
                ),
                _SegBtn(
                  label: 'Umumiy',
                  selected: _overall,
                  onTap: () {
                    setState(() => _overall = true);
                    _saveLs('tracker-f40c', '1');
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: t.bd),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_pillars[_pillar]} amallari ($doneCount/${items.length})',
                    style: TextStyle(color: t.tx, fontSize: _fontSize, fontWeight: FontWeight.w800),
                  ),
                  IconButton(
                    onPressed: _addItem,
                    icon: Icon(Icons.add_circle_outline_rounded, color: t.ac),
                  ),
                ],
              ),
              if (!_loaded)
                const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
              else if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Hali amal qo’shilmagan. “+” tugmasi bilan qo’shing.',
                    style: TextStyle(color: t.mu, fontSize: 13.5),
                  ),
                )
              else
                for (final it in items)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _isDone('${it['id']}', tk),
                    activeColor: const Color(0xFF1BB36B),
                    title: Text(
                      '${it['n'] ?? ''}',
                      style: TextStyle(color: t.tx, fontSize: _fontSize, fontWeight: FontWeight.w600),
                    ),
                    onChanged: (_) => _toggleDone('${it['id']}'),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SegBtn extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegBtn({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? t.ac : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? t.onAc : t.mu,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
