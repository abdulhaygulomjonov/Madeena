import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/storage/app_db.dart';
import '../../core/widgets/rich_text_editor.dart';

class JournalItem {
  final int id;
  final int groupId;
  final String title;
  final String body;
  final bool amal;
  const JournalItem({
    required this.id,
    required this.groupId,
    required this.title,
    required this.body,
    this.amal = false,
  });
}

/// Shared 1:1 implementation for Sunnat, Qur'on, Tazkiyatun nafs,
/// Mujoohadat ush-Shaytoon, Iymon, Islom, and Ehson (`block-03.js`).
class GroupJournalScreen extends ConsumerStatefulWidget {
  final String moduleKey;
  final String moduleTitle;
  const GroupJournalScreen({
    super.key,
    required this.moduleKey,
    required this.moduleTitle,
  });

  @override
  ConsumerState<GroupJournalScreen> createState() => _GroupJournalScreenState();
}

class _GroupJournalScreenState extends ConsumerState<GroupJournalScreen> {
  List<JournalItem> _items = [];
  int _tab = 0; // 0: Hammasi, 1: Amallar
  JournalItem? _editing;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = await ref.read(appDbProvider).db;
    final rows = await d.query(
      'journal_entries',
      where: 'module = ?',
      whereArgs: [widget.moduleKey],
      orderBy: 'sort_order ASC, id ASC',
    );
    if (!mounted) return;
    setState(() {
      _items = rows
          .map((r) => JournalItem(
                id: r['id'] as int,
                groupId: r['group_id'] as int,
                title: r['title'] as String,
                body: r['body'] as String,
                amal: (r['amal'] as int) == 1,
              ))
          .toList();
    });
  }

  Future<void> _saveItem(JournalItem item) async {
    final d = await ref.read(appDbProvider).db;
    await d.insert('journal_entries', {
      'module': widget.moduleKey,
      'id': item.id,
      'group_id': item.groupId,
      'title': item.title,
      'body': item.body,
      'amal': item.amal ? 1 : 0,
      'timeline_sec': 0,
      'sort_order': 0,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    if (_editing != null) {
      var title = _editing!.title;
      var body = _editing!.body;
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                TextButton.icon(
                  onPressed: () async {
                    await _saveItem(JournalItem(
                      id: _editing!.id,
                      groupId: _editing!.groupId,
                      title: title.isEmpty ? widget.moduleTitle : title,
                      body: body,
                      amal: _editing!.amal,
                    ));
                    setState(() => _editing = null);
                  },
                  icon: Icon(Icons.check_rounded, color: t.ac),
                  label: Text(StringsUz.save, style: TextStyle(color: t.ac, fontWeight: FontWeight.w700)),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => setState(() => _editing = null),
                  child: Text(StringsUz.cancel, style: TextStyle(color: t.mu)),
                ),
              ],
            ),
            TextField(
              controller: TextEditingController(text: title),
              onChanged: (v) => title = v,
              style: TextStyle(color: t.tx, fontSize: 18, fontWeight: FontWeight.w800),
              decoration: InputDecoration(
                hintText: 'Sarlavha…',
                hintStyle: TextStyle(color: t.mu),
                border: InputBorder.none,
              ),
            ),
            Expanded(
              child: RichTextMarkerEditor(
                initialText: body,
                readOnly: _tab == 1,
                onChanged: (v) => body = v,
              ),
            ),
          ],
        ),
      );
    }

    final list = _tab == 1 ? _items.where((e) => e.amal).toList() : _items;

    return Stack(
      children: [
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('Hammasi'),
                    selected: _tab == 0,
                    selectedColor: t.ac,
                    labelStyle: TextStyle(color: _tab == 0 ? t.onAc : t.tx, fontWeight: FontWeight.w700),
                    onSelected: (_) => setState(() => _tab = 0),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Amallar'),
                    selected: _tab == 1,
                    selectedColor: t.ac,
                    labelStyle: TextStyle(color: _tab == 1 ? t.onAc : t.tx, fontWeight: FontWeight.w700),
                    onSelected: (_) => setState(() => _tab = 1),
                  ),
                ],
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? Center(
                      child: Text(
                        'Hozircha yozuv yo’q.\n+ tugmasi orqali qo’shing.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: t.mu),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                      itemCount: list.length,
                      itemBuilder: (_, idx) {
                        final it = list[idx];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: t.card,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: t.bd),
                          ),
                          child: ListTile(
                            onTap: () => setState(() => _editing = it),
                            leading: Text(
                              '${idx + 1}',
                              style: TextStyle(color: t.mu, fontWeight: FontWeight.w800),
                            ),
                            title: Text(it.title, style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                            trailing: IconButton(
                              icon: Icon(
                                it.amal ? Icons.star_rounded : Icons.star_outline_rounded,
                                color: it.amal ? t.gold : t.mu,
                              ),
                              onPressed: () => _saveItem(JournalItem(
                                id: it.id,
                                groupId: it.groupId,
                                title: it.title,
                                body: it.body,
                                amal: !it.amal,
                              )),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
        if (_tab == 0)
          Positioned(
            right: 16,
            bottom: 20,
            child: FloatingActionButton(
              backgroundColor: t.ac,
              foregroundColor: t.onAc,
              onPressed: () => setState(() {
                _editing = JournalItem(
                  id: DateTime.now().millisecondsSinceEpoch,
                  groupId: 1,
                  title: '',
                  body: '',
                );
              }),
              child: const Icon(Icons.add_rounded),
            ),
          ),
      ],
    );
  }
}
