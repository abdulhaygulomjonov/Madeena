import '../../core/models/keys.dart';
import 'dart:async';
import '../../core/widgets/tappable.dart';
import '../../core/app_log.dart';
import '../../core/user_error.dart';
import 'dart:convert';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/router.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/storage/original_import.dart';
import '../../core/storage/unified_store.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/storage/table_trash.dart';
import 'original_common.dart';
import 'original_grid_screen.dart';
import 'original_text.dart';
import '../../app/l10n/strings_ui.dart';
part 'original_tables_actions.dart';

/// Asl formatdagi jadvallar (`S.tb`).
class OriginalTablesScreen extends ConsumerStatefulWidget {
  const OriginalTablesScreen({super.key});
  @override
  ConsumerState<OriginalTablesScreen> createState() => _OriginalTablesScreenState();
}

class _OriginalTablesScreenState extends ConsumerState<OriginalTablesScreen> {
  Map<String, Object?>? _env;
  StreamSubscription<void>? _sub;
  String? _error;
  String _query = '';
  Object? _tag;
  String _sort = 'name';
  bool _asc = true;

  Map get _tb => (_env![K.data] as Map)[K.tb] as Map;
  List get _tables => _tb[K.tables] as List;
  List get _tags => (_tb[K.tags] ??= <Object?>[]) as List;

  @override
  void initState() {
    super.initState();
    _load();
    // Sinxron snapshotni almashtirsa, eski nusxa ustidan yozib yubormaymiz.
    final store = ref.read(unifiedStoreProvider);
    _sub = store.changes.listen((_) {
      if (mounted && _env != null && !identical(_env, store.env)) {
        setState(() => _env = store.env);
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final store = ref.read(unifiedStoreProvider);
      final env = await store.ensureLoaded();
      final sortLs = store.getLs('tb-sort');
      final ascLs = store.getLs('tb-asc');
      if (mounted) {
        setState(() {
          _env = env;
          if (sortLs != null && sortLs.isNotEmpty) _sort = sortLs;
          if (ascLs != null) _asc = ascLs != '0';
          _error = null;
        });
      }
    } catch (e, st) {
      AppLog.error(e, st, 'tables_load');
      if (mounted) setState(() => _error = userError(e));
    }
  }

  void _change(VoidCallback edit) {
    if (!mounted || _env == null) return;
    setState(edit);
    ref.read(unifiedStoreProvider).saveEdited(_env!);
  }

  int _naturalCompare(String a, String b) {
    final ra = RegExp(r'^(\d+)').firstMatch(a.trim());
    final rb = RegExp(r'^(\d+)').firstMatch(b.trim());
    if (ra != null && rb != null) {
      final na = int.tryParse(ra.group(1)!) ?? 0;
      final nb = int.tryParse(rb.group(1)!) ?? 0;
      if (na != nb) return na.compareTo(nb);
    }
    return a.toLowerCase().compareTo(b.toLowerCase());
  }

  List<Map> _shown() {
    final out = [
      for (final t in _tables)
        if ((_tag == null || ((t[K.tags] as List?) ?? const []).contains(_tag)) &&
            '${t[K.n]}'.toLowerCase().contains(_query.toLowerCase()))
          t as Map,
    ];
    out.sort((a, b) {
      final r = _sort == 'name'
          ? _naturalCompare('${a[K.n]}', '${b[K.n]}')
          : ((a[_sort == 'new' ? 'id' : 'm'] ?? 0) as num).compareTo((b[_sort == 'new' ? 'id' : 'm'] ?? 0) as num);
      return _asc ? r : -r;
    });
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    final ready = _env != null;
    final list = ready ? _shown() : const <Map>[];
    String? activeTagName;
    if (ready && _tag != null) {
      for (final g in _tags) {
        if (g[K.id] == _tag) activeTagName = '${g[K.n]}';
      }
    }

    // Group by leading number (tbGroupKey)
    final grouped = <String, List<Map>>{};
    for (final t in list) {
      final k = tbGroupKey('${t[K.n]}');
      final label = k.isEmpty ? 'Boshqa' : k;
      grouped.putIfAbsent(label, () => []).add(t);
    }

    return Scaffold(
      backgroundColor: tk.bg,
      floatingActionButton: ready
          ? FloatingActionButton.extended(
              backgroundColor: tk.ac,
              foregroundColor: tk.onAc,
              onPressed: _newTable,
              label: const Text(UiStr.sJadval, style: TextStyle(fontWeight: FontWeight.w800)),
            )
          : null,
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _load, child: const Text(UiStr.qaytaUrinish)),
                ]),
              ),
            )
          : !ready
              ? Center(child: FilledButton(onPressed: _pickBackup, child: const Text(UiStr.sZaxiraFayliniTanlash)))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: tk.card,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: tk.bd),
                            ),
                            child: TextField(
                              style: TextStyle(color: tk.tx, fontSize: 14.5),
                              decoration: InputDecoration(
                                hintText: UiStr.sJadvallardanQidirish,
                                hintStyle: TextStyle(color: tk.mu),
                                prefixIcon: Icon(Icons.search_rounded, color: tk.mu, size: 20),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              onChanged: (v) => setState(() => _query = v),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: UiStr.sSaralash,
                          onPressed: _sortMenu,
                          icon: Icon(Icons.sort_rounded, color: tk.tx),
                        ),
                        IconButton(
                          tooltip: UiStr.sCsvZaxira,
                          onPressed: () async {
                            final act = await pickMenu(context, 'Jadvallar', {
                              K.tags: 'Teglarni boshqarish',
                              K.csv: 'CSV fayldan import',
                              K.bak: 'Zaxira faylidan import',
                            });
                            if (act == 'tags') _manageTags();
                            if (act == 'csv') _importCsv();
                            if (act == 'bak') _pickBackup();
                          },
                          icon: Icon(Icons.more_vert_rounded, color: tk.tx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Flexible(
                          child: Tappable(minTap: true, 
                          onTap: _manageTags,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              color: tk.card,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: tk.bd),
                            ),
                            child: Text(
                              '${activeTagName ?? 'Hamma jadvallar'} (${list.length}) ▾',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: tk.tx, fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (list.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 48),
                        child: Center(
                          child: Text(
                            _tables.isEmpty ? 'Jadval yo’q. “+ Jadval” tugmasi bilan yarating.' : 'Hech narsa topilmadi',
                            style: TextStyle(color: tk.mu, fontSize: 14.5),
                          ),
                        ),
                      )
                    else
                      for (final entry in grouped.entries) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
                          child: Text(
                            entry.key,
                            style: TextStyle(color: tk.mu, fontSize: 12.5, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                          ),
                        ),
                        for (final t in entry.value)
                          Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: tk.card,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: tk.bd),
                              boxShadow: tk.cardShadow,
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => _open(t),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${t[K.n]}',
                                            style: TextStyle(color: tk.tx, fontSize: 15.5, fontWeight: FontWeight.w800),
                                          ),
                                          if (((t[K.tags] as List?) ?? const []).isNotEmpty) ...[
                                            const SizedBox(height: 6),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              children: [
                                                for (final g in _tags)
                                                  if (((t[K.tags] as List?) ?? const []).contains(g[K.id]))
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: hexColor(g[K.c]) ?? tk.ac,
                                                        borderRadius: BorderRadius.circular(10),
                                                      ),
                                                      child: Text(
                                                        '${g[K.n]}',
                                                        style: TextStyle(
                                                          color: textOn(hexColor(g[K.c]) ?? tk.ac),
                                                          fontSize: 12,
                                                          fontWeight: FontWeight.w700,
                                                        ),
                                                      ),
                                                    ),
                                              ],
                                            ),
                                          ],
                                          const SizedBox(height: 4),
                                          Text(
                                            '${(t[K.rows] as List).length} qator · ${(t[K.cols] as List).length} ustun',
                                            style: TextStyle(color: tk.mu, fontSize: 12.5),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(tooltip: UiStr.a11yQoshimcha, 
                                      onPressed: () => _tableMenu(t),
                                      icon: Icon(Icons.more_vert_rounded, color: tk.mu),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                  ],
                ),
    );
  }
}

Map<String, Object?> _cloneJson(Map t) => jsonDecode(jsonEncode(t)) as Map<String, Object?>;
