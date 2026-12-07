import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/storage/app_db.dart';
import '../../core/widgets/modal_sheet.dart';

class TimelineBlock {
  final int id;
  final String section;
  final String title;
  final int startMin;
  final int endMin;
  const TimelineBlock({
    required this.id,
    required this.section,
    required this.title,
    required this.startMin,
    required this.endMin,
  });
}

class TimelineEditorScreen extends ConsumerStatefulWidget {
  const TimelineEditorScreen({super.key});

  @override
  ConsumerState<TimelineEditorScreen> createState() => _TimelineEditorScreenState();
}

class _TimelineEditorScreenState extends ConsumerState<TimelineEditorScreen> {
  int _tab = 0; // 0: Kun jadvali, 1: Faoliyatlar
  List<TimelineBlock> _blocks = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = await ref.read(appDbProvider).db;
    final rows = await d.query('timeline_blocks', orderBy: 'start_min ASC, id DESC');
    if (!mounted) return;
    setState(() {
      _blocks = rows
          .map((r) => TimelineBlock(
                id: r['id'] as int,
                section: r['section'] as String,
                title: r['title'] as String,
                startMin: (r['start_min'] as int?) ?? 0,
                endMin: (r['end_min'] as int?) ?? 60,
              ))
          .toList();
    });
  }

  void _addBlockSheet() {
    final ctrl = TextEditingController();
    showAppModal(
      context: context,
      title: '+ Blok',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Blok nomi…'),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              final text = ctrl.text.trim();
              if (text.isEmpty) return;
              final d = await ref.read(appDbProvider).db;
              await d.insert('timeline_blocks', {
                'id': DateTime.now().millisecondsSinceEpoch,
                'section': 'Kun jadvali',
                'title': text,
                'start_min': 360,
                'end_min': 420,
                'updated_at': DateTime.now().millisecondsSinceEpoch,
              });
              if (mounted) Navigator.of(context).pop();
              await _load();
            },
            child: const Text(StringsUz.save),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('Kun jadvali'),
                selected: _tab == 0,
                selectedColor: t.ac,
                labelStyle: TextStyle(color: _tab == 0 ? t.onAc : t.tx, fontWeight: FontWeight.w700),
                onSelected: (_) => setState(() => _tab = 0),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Faoliyatlar'),
                selected: _tab == 1,
                selectedColor: t.ac,
                labelStyle: TextStyle(color: _tab == 1 ? t.onAc : t.tx, fontWeight: FontWeight.w700),
                onSelected: (_) => setState(() => _tab = 1),
              ),
              const Spacer(),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: t.ac, foregroundColor: t.onAc),
                onPressed: _addBlockSheet,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Blok'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _blocks.isEmpty
              ? Center(
                  child: Text('Hozircha blok yo’q.', style: TextStyle(color: t.mu)),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  itemCount: _blocks.length,
                  itemBuilder: (_, idx) {
                    final b = _blocks[idx];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: t.card,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: t.bd),
                      ),
                      child: ListTile(
                        title: Text(b.title, style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                        subtitle: Text(b.section, style: TextStyle(color: t.mu, fontSize: 12.5)),
                        trailing: IconButton(
                          icon: Icon(Icons.delete_outline, color: t.mu),
                          onPressed: () async {
                            final d = await ref.read(appDbProvider).db;
                            await d.delete('timeline_blocks', where: 'id = ?', whereArgs: [b.id]);
                            await _load();
                          },
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
