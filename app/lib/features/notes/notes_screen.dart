import '../../core/models/keys.dart';
import '../../core/app_log.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/storage/unified_store.dart';
import '../../core/widgets/rich_text_editor.dart';
import '../../app/l10n/strings_ui.dart';

const _kDefaultNoteTitle = 'Eslatma';

class NoteEntry {
  final String id;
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

class _NotesScreenState extends ConsumerState<NotesScreen> with WidgetsBindingObserver {
  List<NoteEntry> _notes = [];
  String _query = '';
  NoteEntry? _editing;
  StreamSubscription? _sub;

  late final UnifiedStore _store;
  final TextEditingController _titleCtrl = TextEditingController();
  String _initialBody = '';
  String _body = '';
  bool _dirty = false;
  bool _persisted = false;
  Timer? _saveTimer;
  Future<void> _chain = Future<void>.value();

  @override
  void initState() {
    super.initState();
    _store = ref.read(unifiedStoreProvider);
    WidgetsBinding.instance.addObserver(this);
    _load();
    _sub = _store.changes.listen((_) => _load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Ilova fonga o'tganda yoki yopilganda yozilgan matn darhol saqlanadi.
    if (state != AppLifecycleState.resumed) unawaited(_flush());
  }

  void _openEditor(NoteEntry n, {required bool existing}) {
    _saveTimer?.cancel();
    _titleCtrl.text = n.title;
    _initialBody = n.body;
    _body = n.body;
    _dirty = false;
    _persisted = existing;
    setState(() => _editing = n);
  }

  void _scheduleSave() {
    _dirty = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 100), () => unawaited(_flush()));
  }

  /// O'zgarishni zanjir bo'yicha (ketma-ket) saqlaydi; matn bo'sh yangi eslatma yaratilmaydi.
  Future<void> _flush() {
    _saveTimer?.cancel();
    final cur = _editing;
    if (cur == null || !_dirty) return _chain;
    final title = _titleCtrl.text.trim();
    final body = _body;
    _dirty = false;
    if (!_persisted && title.isEmpty && body.trim().isEmpty) return _chain;
    _persisted = true;
    final note = NoteEntry(
      id: cur.id,
      title: title.isEmpty ? _kDefaultNoteTitle : title,
      body: body,
      tags: cur.tags,
    );
    _chain = _chain.then((_) => _persist(note)).catchError((Object e, StackTrace st) { AppLog.error(e, st, 'notes.persist'); });
    return _chain;
  }

  Future<void> _closeEditor() async {
    await _flush();
    if (!mounted) return;
    setState(() => _editing = null);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    unawaited(_flush());
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final store = _store;
    await store.ensureLoaded();
    final raw = store.getLs('notes-v1');
    final list = <NoteEntry>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        final items = decoded is Map ? ((decoded[K.items] as List?) ?? const []) : const [];
        for (final it in items) {
          if (it is! Map) continue;
          list.add(NoteEntry(
            id: '${it[K.id] ?? ''}',
            title: '${it[K.t] ?? ''}',
            body: '${it[K.x] ?? ''}',
            tags: ((it[K.g] as List?) ?? const []).map((e) => '$e').toList(),
          ));
        }
      } catch (err, stack) { AppLog.error(err, stack); }
    }
    if (!mounted) return;
    setState(() => _notes = list);
  }

  Future<void> _persist(NoteEntry note) async {
    final store = _store;
    await store.ensureLoaded();
    Map<String, Object?> doc = {K.v: 3, K.items: <Object?>[]};
    final raw = store.getLs('notes-v1');
    if (raw != null && raw.isNotEmpty) {
      try {
        final d = jsonDecode(raw);
        if (d is Map<String, Object?>) doc = d;
      } catch (err, stack) { AppLog.error(err, stack); }
    }
    final items = List<Object?>.from((doc[K.items] as List?) ?? const []);
    final idx = items.indexWhere((x) => x is Map && '${x[K.id]}' == note.id);
    final entry = <String, Object?>{
      K.id: note.id,
      K.t: note.title,
      K.x: note.body,
      if (note.tags.isNotEmpty) K.g: note.tags,
      K.m: DateTime.now().millisecondsSinceEpoch,
    };
    if (idx >= 0) {
      items[idx] = entry;
    } else {
      items.insert(0, entry);
    }
    doc[K.items] = items;
    await store.setLs('notes-v1', jsonEncode(doc));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    if (_editing != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                TextButton.icon(
                  onPressed: _closeEditor,
                  icon: Icon(Icons.check_rounded, color: t.ac),
                  label: Text(StringsUz.save, style: TextStyle(color: t.ac, fontWeight: FontWeight.w700)),
                ),
                const Spacer(),
              ],
            ),
            TextField(
              controller: _titleCtrl,
              onChanged: (_) => _scheduleSave(),
              style: TextStyle(color: t.tx, fontSize: 18, fontWeight: FontWeight.w800),
              decoration: InputDecoration(
                hintText: UiStr.sSarlavha,
                hintStyle: TextStyle(color: t.mu),
                border: InputBorder.none,
              ),
            ),
            Expanded(
              child: RichTextMarkerEditor(
                key: ValueKey(_editing!.id),
                initialText: _initialBody,
                onChanged: (v) {
                  if (v == _body) return;
                  _body = v;
                  _scheduleSave();
                },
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
                        UiStr.sHaliEslatmaYoqNyangisini,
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
                            onTap: () => _openEditor(n, existing: true),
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
        tooltip: UiStr.a11yYangiEslatma,
            backgroundColor: t.ac,
            foregroundColor: t.onAc,
            onPressed: () => _openEditor(
              NoteEntry(id: 'n${DateTime.now().millisecondsSinceEpoch}', title: '', body: ''),
              existing: false,
            ),
            child: const Icon(Icons.add_rounded),
          ),
        ),
      ],
    );
  }
}
