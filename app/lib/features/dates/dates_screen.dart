import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/storage/unified_store.dart';
import '../../app/l10n/strings_ui.dart';

class DateItem {
  final int id;
  final String title;
  final String dateIso;
  final int? remindDays;
  final String? remindTime;
  const DateItem({
    required this.id,
    required this.title,
    required this.dateIso,
    this.remindDays,
    this.remindTime,
  });
}

class DatesScreen extends ConsumerStatefulWidget {
  const DatesScreen({super.key});

  @override
  ConsumerState<DatesScreen> createState() => _DatesScreenState();
}

class _DatesScreenState extends ConsumerState<DatesScreen> {
  final _titleCtrl = TextEditingController();
  DateTime _pickedDate = DateTime.now();
  int? _remindDays;
  String _remindTime = '09:00';
  List<DateItem> _items = [];
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _load();
    _sub = ref.read(unifiedStoreProvider).changes.listen((_) => _load());
  }

  @override
  void dispose() {
    _sub?.cancel();
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final store = ref.read(unifiedStoreProvider);
    await store.ensureLoaded();
    final raw = (store.getData('dates') as List?) ?? const [];
    final list = <DateItem>[];
    for (final r in raw) {
      if (r is! Map) continue;
      list.add(DateItem(
        id: (r['id'] as num?)?.toInt() ?? 0,
        title: '${r['t'] ?? ''}',
        dateIso: '${r['d'] ?? ''}',
        remindDays: (r['rd'] as num?)?.toInt(),
        remindTime: r['rt']?.toString(),
      ));
    }
    list.sort((a, b) => a.dateIso.compareTo(b.dateIso));
    if (!mounted) return;
    setState(() => _items = list);
  }

  Future<void> _add() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    final iso =
        '${_pickedDate.year.toString().padLeft(4, '0')}-${_pickedDate.month.toString().padLeft(2, '0')}-${_pickedDate.day.toString().padLeft(2, '0')}';
    await ref.read(unifiedStoreProvider).mutateData((data) {
      final list = List<dynamic>.from((data['dates'] as List?) ?? const []);
      list.add({
        'id': DateTime.now().millisecondsSinceEpoch,
        't': title,
        'd': iso,
        if (_remindDays != null) 'rd': _remindDays,
        if (_remindDays != null) 'rt': _remindTime,
      });
      data['dates'] = list;
    });
    _titleCtrl.clear();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: t.bd),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _titleCtrl,
                style: TextStyle(color: t.tx),
                decoration: InputDecoration(
                  hintText: UiStr.sSanaNomi,
                  hintStyle: TextStyle(color: t.mu),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _pickedDate,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (!mounted || picked == null) return;
                        setState(() => _pickedDate = picked);
                      },
                      icon: Icon(Icons.calendar_today, size: 16, color: t.ac),
                      label: Text(
                        '${_pickedDate.day}.${_pickedDate.month}.${_pickedDate.year}',
                        style: TextStyle(color: t.tx),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DropdownButton<int?>(
                    value: _remindDays,
                    hint: Text(UiStr.sEslatma, style: TextStyle(color: t.mu)),
                    items: const [
                      DropdownMenuItem(value: null, child: Text(UiStr.sKerakEmas)),
                      DropdownMenuItem(value: 0, child: Text(UiStr.sShuKuni)),
                      DropdownMenuItem(value: 1, child: Text(UiStr.s1KunOldin)),
                      DropdownMenuItem(value: 3, child: Text(UiStr.s3KunOldin)),
                      DropdownMenuItem(value: 7, child: Text(UiStr.s1HaftaOldin)),
                    ],
                    onChanged: (v) => setState(() => _remindDays = v),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: t.ac, foregroundColor: t.onAc),
                onPressed: _add,
                child: const Text(UiStr.sSanaQoshish),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ..._items.map(
          (it) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: t.bd),
            ),
            child: ListTile(
              title: Text(it.title, style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
              subtitle: Text(
                it.remindDays == null ? it.dateIso : '${it.dateIso} · ${it.remindDays == 0 ? 'shu kuni' : '${it.remindDays} kun oldin'}, ${it.remindTime ?? '09:00'}',
                style: TextStyle(color: t.mu, fontSize: 12.5),
              ),
              trailing: IconButton(tooltip: UiStr.sOchirish, 
                icon: Icon(Icons.delete_outline, color: t.mu),
                onPressed: () async {
                  await ref.read(unifiedStoreProvider).mutateData((data) {
                    final list = List<dynamic>.from((data['dates'] as List?) ?? const []);
                    list.removeWhere((x) => x is Map && (x['id'] as num?)?.toInt() == it.id);
                    data['dates'] = list;
                  });
                  await _load();
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}
