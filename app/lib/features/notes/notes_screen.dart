import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/storage/app_db.dart';
import '../../core/widgets/rich_text_editor.dart';

class NoteEntry {
  final int id;
  final String title;
  final String body;
  final List<String> tags;
  const NoteEntry({required this.id, required this.title, required this.body, this.tags = const []});
}

class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key});

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen> {
  List<NoteEntry> _notes = [];
  String _query = '';
  NoteEntry? _editing;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = await ref.read(appDbProvider).db;
    final rows = await d.query('notes', orderBy: 'updated_at DESC');
    if (!mounted) return;
    setState(() {
      _notes = rows
          .map((r) => NoteEntry(
                id: r['id'] as int,
                title: r['title'] as String,
                body: r['body'] as String,
                tags: (jsonDecode((r['tags_json'] as String?) ?? '[]') as List)
                    .map((e) => e.toString())
                    .toList(),
              ))
          .toList();
    });
  }

  Future<void> _saveNote(NoteEntry note) async {
    final d = await ref.read(appDbProvider).db;
    await d.insert(
      'notes',
      {
        'id': note.id,
        'title': note.title,
        'body': note.body,
        'tags_json': jsonEncode(note.tags),
        'pinned': 0,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
    );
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
                    await _saveNote(NoteEntry(id: _editing!.id, title: title.isEmpty ? 'Eslatma' : title, body: body));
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
                hintText: 'Sarlavha',
                hintStyle: TextStyle(color: t.mu),
                border: InputBorder.none,
              ),
            ),
            Expanded(
              child: RichTextMarkerEditor(
                initialText: body,
                onChanged: (v) => body = v,
              ),
            ),
          ],
        ),
      );
    }

    final filtered = _notes
        .where((n) => _query.isEmpty || n.title.toLowerCase().contains(_query) || n.body.toLowerCase().contains(_query))
        .toList();

    return Stack(
      children: [
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                style: TextStyle(color: t.tx),
                decoration: InputDecoration(
                  hintText: StringsUz.search,
                  hintStyle: TextStyle(color: t.mu),
                  filled: true,
                  fillColor: t.card,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(color: t.bd),
                  ),
                ),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        'Hali eslatma yo’q.\nYangisini qo’shish uchun + ni bosing.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: t.mu, fontSize: 14),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                      itemCount: filtered.length,
                      itemBuilder: (_, idx) {
                        final n = filtered[idx];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: t.card,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: t.bd),
                          ),
                          child: ListTile(
                            onTap: () => setState(() => _editing = n),
                            title: Text(n.title, style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                            subtitle: Text(n.body, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: t.mu)),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
        Positioned(
          right: 16,
          bottom: 20,
          child: FloatingActionButton(
            backgroundColor: t.ac,
            foregroundColor: t.onAc,
            onPressed: () => setState(
              () => _editing = NoteEntry(id: DateTime.now().millisecondsSinceEpoch, title: '', body: ''),
            ),
            child: const Icon(Icons.add_rounded),
          ),
        ),
      ],
    );
  }
}
