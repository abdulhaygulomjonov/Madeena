import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/storage/app_db.dart';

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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = await ref.read(appDbProvider).db;
    final rows = await d.query('dates_items', orderBy: 'date_iso ASC');
    if (!mounted) return;
    setState(() {
      _items = rows
          .map((r) => DateItem(
                id: r['id'] as int,
                title: r['title'] as String,
                dateIso: r['date_iso'] as String,
                remindDays: r['remind_days'] as int?,
                remindTime: r['remind_time'] as String?,
              ))
          .toList();
    });
  }

  Future<void> _add() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    final iso =
        '${_pickedDate.year.toString().padLeft(4, '0')}-${_pickedDate.month.toString().padLeft(2, '0')}-${_pickedDate.day.toString().padLeft(2, '0')}';
    final d = await ref.read(appDbProvider).db;
    await d.insert('dates_items', {
      'id': DateTime.now().millisecondsSinceEpoch,
      'title': title,
      'date_iso': iso,
      'remind_days': _remindDays,
      'remind_time': _remindDays == null ? null : _remindTime,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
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
                  hintText: 'Sana nomi…',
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
                        if (picked != null) setState(() => _pickedDate = picked);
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
                    hint: Text('Eslatma', style: TextStyle(color: t.mu)),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('Kerak emas')),
                      DropdownMenuItem(value: 0, child: Text('Shu kuni')),
                      DropdownMenuItem(value: 1, child: Text('1 kun oldin')),
                      DropdownMenuItem(value: 3, child: Text('3 kun oldin')),
                      DropdownMenuItem(value: 7, child: Text('1 hafta oldin')),
                    ],
                    onChanged: (v) => setState(() => _remindDays = v),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: t.ac, foregroundColor: t.onAc),
                onPressed: _add,
                child: const Text('Sana qo’shish'),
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
              trailing: IconButton(
                icon: Icon(Icons.delete_outline, color: t.mu),
                onPressed: () async {
                  final d = await ref.read(appDbProvider).db;
                  await d.delete('dates_items', where: 'id = ?', whereArgs: [it.id]);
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
