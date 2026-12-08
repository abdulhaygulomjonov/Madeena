import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/router.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/storage/app_db.dart';
import '../../core/widgets/modal_sheet.dart';
import 'table_models.dart';

class TablesNotifier extends StateNotifier<List<TableModel>> {
  final AppDb _db;
  TablesNotifier(this._db) : super([]) {
    loadAll();
  }

  Future<void> loadAll() async {
    final d = await _db.db;
    final metas = await d.query('tables_meta', orderBy: 'sort_order ASC, id DESC');
    final out = <TableModel>[];
    for (final m in metas) {
      final tid = m['id'] as int;
      final cols = (jsonDecode(m['cols_json'] as String) as List)
          .map((e) => TableCol.fromJson(e as Map<String, dynamic>))
          .toList();
      final rowMaps = await _db.loadTableRows(tid, limit: 2000, offset: 0);
      final rows = rowMaps
          .map((r) => TableRowModel(
                id: r['row_id'] as int,
                v: jsonDecode(r['cells_json'] as String) as Map<String, dynamic>,
                bg: r['styles_json'] != null
                    ? (jsonDecode(r['styles_json'] as String) as Map<String, dynamic>)
                        .map((k, v) => MapEntry(k, v.toString()))
                    : const {},
              ))
          .toList();
      out.add(TableModel(id: tid, name: m['name'] as String, cols: cols, rows: rows));
    }
    state = out;
  }

  Future<TableModel> createTable(String name) async {
    final tid = DateTime.now().millisecondsSinceEpoch;
    final cols = const [
      TableCol(id: 'c1', name: 'Nomi', type: ColType.text, width: 140),
      TableCol(id: 'c2', name: 'Miqdor', type: ColType.amt, width: 100),
      TableCol(id: 'c3', name: 'Holat', type: ColType.chk, width: 80),
    ];
    final rows = [
      TableRowModel(id: 1, v: {'c1': '', 'c2': '', 'c3': 0}),
    ];
    final table = TableModel(id: tid, name: name, cols: cols, rows: rows);
    state = [table, ...state];

    final d = await _db.db;
    await d.insert('tables_meta', {
      'id': tid,
      'name': name,
      'cols_json': table.colsToJson(),
      'sort_order': 0,
      'updated_at': tid,
    });
    await _db.upsertTableRow(tableId: tid, rowId: 1, rowIndex: 0, cells: rows[0].v);
    return table;
  }

  Future<void> updateCell(int tableId, int rowIdx, String colId, dynamic value) async {
    TableModel? target;
    state = [
      for (final t in state)
        if (t.id == tableId)
          (target = t.copyWith(
            rows: [
              for (var i = 0; i < t.rows.length; i++)
                if (i == rowIdx)
                  t.rows[i].copyWith(v: {...t.rows[i].v, colId: value})
                else
                  t.rows[i],
            ],
          ))
        else
          t,
    ];
    if (target != null && rowIdx < target.rows.length) {
      final row = target.rows[rowIdx];
      await _db.upsertTableRow(
        tableId: tableId,
        rowId: row.id,
        rowIndex: rowIdx,
        cells: row.v,
        styles: row.bg.isEmpty ? null : row.bg,
      );
    }
  }

  Future<void> setCellColor(int tableId, int rowIdx, String colId, String? hex) async {
    TableModel? target;
    state = [
      for (final t in state)
        if (t.id == tableId)
          (target = t.copyWith(
            rows: [
              for (var i = 0; i < t.rows.length; i++)
                if (i == rowIdx)
                  t.rows[i].copyWith(
                    bg: hex == null
                        ? (Map<String, String>.from(t.rows[i].bg)..remove(colId))
                        : {...t.rows[i].bg, colId: hex},
                  )
                else
                  t.rows[i],
            ],
          ))
        else
          t,
    ];
    if (target != null && rowIdx < target.rows.length) {
      final row = target.rows[rowIdx];
      await _db.upsertTableRow(
        tableId: tableId,
        rowId: row.id,
        rowIndex: rowIdx,
        cells: row.v,
        styles: row.bg.isEmpty ? null : row.bg,
      );
    }
  }

  Future<void> addRows(int tableId, int count) async {
    final idx = state.indexWhere((t) => t.id == tableId);
    if (idx < 0) return;
    final t = state[idx];
    final baseId = DateTime.now().millisecondsSinceEpoch;
    final newRows = List.generate(count, (i) => TableRowModel(id: baseId + i, v: {}));
    final updated = t.copyWith(rows: [...t.rows, ...newRows]);
    state = [
      for (var i = 0; i < state.length; i++) if (i == idx) updated else state[i],
    ];
    for (var i = 0; i < newRows.length; i++) {
      await _db.upsertTableRow(
        tableId: tableId,
        rowId: newRows[i].id,
        rowIndex: t.rows.length + i,
        cells: const {},
      );
    }
  }


  Future<void> updateColumns(int tableId, List<TableCol> cols) async {
    TableModel? target;
    state = [
      for (final t in state)
        if (t.id == tableId) (target = t.copyWith(cols: cols)) else t,
    ];
    if (target != null) {
      final d = await _db.db;
      await d.update(
        'tables_meta',
        {'cols_json': target.colsToJson(), 'updated_at': DateTime.now().millisecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: [tableId],
      );
    }
  }

  Future<void> deleteTable(int tableId) async {
    state = state.where((t) => t.id != tableId).toList();
    final d = await _db.db;
    await d.delete('tables_meta', where: 'id = ?', whereArgs: [tableId]);
    await d.delete('table_rows', where: 'table_id = ?', whereArgs: [tableId]);
  }
}

final tablesProvider = StateNotifierProvider<TablesNotifier, List<TableModel>>((ref) {
  return TablesNotifier(ref.watch(appDbProvider));
});

class TablesListScreen extends ConsumerStatefulWidget {
  const TablesListScreen({super.key});

  @override
  ConsumerState<TablesListScreen> createState() => _TablesListScreenState();
}

class _TablesListScreenState extends ConsumerState<TablesListScreen> {
  String _query = '';

  void _newTableDialog() {
    final ctrl = TextEditingController();
    showAppModal(
      context: context,
      title: 'Yangi jadval',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Jadval nomi…'),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              final table = await ref.read(tablesProvider.notifier).createTable(name);
              if (!mounted) return;
              Navigator.of(context).pop();
              ref.read(navProvider.notifier).openTable(table.id);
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
    final tables = ref.watch(tablesProvider);
    final filtered = tables
        .where((tb) => _query.isEmpty || tb.name.toLowerCase().contains(_query))
        .toList();

    return Stack(
      children: [
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
              child: TextField(
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                style: TextStyle(color: t.tx),
                decoration: InputDecoration(
                  hintText: 'Jadval qidirish',
                  hintStyle: TextStyle(color: t.mu),
                  filled: true,
                  fillColor: t.card,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide(color: t.bd),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Row(
                children: [
                  Text(
                    'Hamma jadvallar (${filtered.length}) ▾',
                    style: TextStyle(color: t.mu, fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  Text('Saralash', style: TextStyle(color: t.mu, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 20),
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: t.card.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: t.bd),
                        ),
                        child: Text(
                          'Jadval yo’q. “+ Jadval” tugmasi bilan yarating.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: t.mu, fontSize: 13.5),
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                      itemCount: filtered.length,
                      itemBuilder: (_, idx) {
                        final tb = filtered[idx];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: t.card,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: t.bd),
                          ),
                          child: ListTile(
                            onTap: () => ref.read(navProvider.notifier).openTable(tb.id),
                            title: Text(tb.name, style: TextStyle(color: t.tx, fontWeight: FontWeight.w800)),
                            subtitle: Text(
                              '${tb.rows.length} qator · ${tb.cols.length} ustun',
                              style: TextStyle(color: t.mu, fontSize: 12.5),
                            ),
                            trailing: IconButton(
                              icon: Icon(Icons.more_vert_rounded, color: t.mu),
                              onPressed: () {
                                showAppModal(
                                  context: context,
                                  title: tb.name,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ListTile(
                                        title: const Text('Ochish'),
                                        onTap: () {
                                          Navigator.of(context).pop();
                                          ref.read(navProvider.notifier).openTable(tb.id);
                                        },
                                      ),
                                      ListTile(
                                        title: const Text('CSV eksport'),
                                        onTap: () {
                                          Clipboard.setData(ClipboardData(text: tb.toCsv()));
                                          Navigator.of(context).pop();
                                          showAppToast(context, 'CSV buferga nusxalandi');
                                        },
                                      ),
                                      ListTile(
                                        title: Text(StringsUz.delete, style: TextStyle(color: t.rd)),
                                        onTap: () {
                                          Navigator.of(context).pop();
                                          ref.read(tablesProvider.notifier).deleteTable(tb.id);
                                        },
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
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
          child: GestureDetector(
            onTap: _newTableDialog,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: t.ac,
                borderRadius: BorderRadius.circular(26),
                boxShadow: t.cardShadow,
              ),
              child: Text(
                '+ Jadval',
                style: TextStyle(color: t.onAc, fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
