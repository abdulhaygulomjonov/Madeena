import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/widgets/modal_sheet.dart';
import 'formula_engine.dart';
import 'table_models.dart';
import 'tables_list_screen.dart';

class _UndoEntry {
  final int rowIdx;
  final String colId;
  final dynamic prevValue;
  const _UndoEntry(this.rowIdx, this.colId, this.prevValue);
}

class TableGridScreen extends ConsumerStatefulWidget {
  final int tableId;
  const TableGridScreen({super.key, required this.tableId});

  @override
  ConsumerState<TableGridScreen> createState() => _TableGridScreenState();
}

class _TableGridScreenState extends ConsumerState<TableGridScreen> {
  CellCoord? _selStart;
  CellCoord? _selEnd;
  final List<_UndoEntry> _undoStack = [];
  String _search = '';
  String? _sortColId;
  bool _sortAsc = true;
  String? _filterColId;
  String _filterVal = '';

  bool _inSelection(int r, int c) {
    if (_selStart == null || _selEnd == null) return false;
    final rMin = _selStart!.row < _selEnd!.row ? _selStart!.row : _selEnd!.row;
    final rMax = _selStart!.row > _selEnd!.row ? _selStart!.row : _selEnd!.row;
    final cMin = _selStart!.col < _selEnd!.col ? _selStart!.col : _selEnd!.col;
    final cMax = _selStart!.col > _selEnd!.col ? _selStart!.col : _selEnd!.col;
    return r >= rMin && r <= rMax && c >= cMin && c <= cMax;
  }

  int _selectedCount() {
    if (_selStart == null || _selEnd == null) return 0;
    return ((_selStart!.row - _selEnd!.row).abs() + 1) *
        ((_selStart!.col - _selEnd!.col).abs() + 1);
  }

  List<CellCoord> _selectedCoords() {
    if (_selStart == null || _selEnd == null) return [];
    final rMin = _selStart!.row < _selEnd!.row ? _selStart!.row : _selEnd!.row;
    final rMax = _selStart!.row > _selEnd!.row ? _selStart!.row : _selEnd!.row;
    final cMin = _selStart!.col < _selEnd!.col ? _selStart!.col : _selEnd!.col;
    final cMax = _selStart!.col > _selEnd!.col ? _selStart!.col : _selEnd!.col;
    final out = <CellCoord>[];
    for (var r = rMin; r <= rMax; r++) {
      for (var c = cMin; c <= cMax; c++) {
        out.add(CellCoord(r, c));
      }
    }
    return out;
  }

  void _editColumnSheet(TableModel table, TableCol col) {
    final nameCtrl = TextEditingController(text: col.name);
    var type = col.type;
    var width = col.width;
    var bold = col.bold;
    var italic = col.italic;

    showAppModal(
      context: context,
      title: 'Ustun: ${col.name}',
      child: StatefulBuilder(
        builder: (ctx, setS) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Ustun nomi')),
              const SizedBox(height: 8),
              DropdownButtonFormField<ColType>(
                value: type,
                decoration: const InputDecoration(labelText: 'Turi'),
                items: ColType.values
                    .map((t) => DropdownMenuItem(value: t, child: Text(t.name)))
                    .toList(),
                onChanged: (v) => setS(() => type = v ?? ColType.text),
              ),
              Slider(
                value: width.clamp(60, 260),
                min: 60,
                max: 260,
                onChanged: (v) => setS(() => width = v),
              ),
              Row(
                children: [
                  Checkbox(value: bold, onChanged: (v) => setS(() => bold = v ?? false)),
                  const Text('Qalin'),
                  const SizedBox(width: 12),
                  Checkbox(value: italic, onChanged: (v) => setS(() => italic = v ?? false)),
                  const Text('Qiya'),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        setState(() {
                          _sortColId = col.id;
                          _sortAsc = true;
                        });
                        Navigator.of(ctx).pop();
                      },
                      child: const Text('Saralash A→Z'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        setState(() {
                          _sortColId = col.id;
                          _sortAsc = false;
                        });
                        Navigator.of(ctx).pop();
                      },
                      child: const Text('Saralash Z→A'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () async {
                  final nextCols = table.cols
                      .map((c) => c.id == col.id
                          ? c.copyWith(
                              name: nameCtrl.text.trim().isEmpty ? c.name : nameCtrl.text.trim(),
                              type: type,
                              width: width,
                              bold: bold,
                              italic: italic,
                            )
                          : c)
                      .toList();
                  await ref.read(tablesProvider.notifier).updateColumns(table.id, nextCols);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
                child: const Text(StringsUz.save),
              ),
            ],
          );
        },
      ),
    );
  }

  void _editCell(TableModel table, int rowIdx, TableCol col) {
    if (col.type == ColType.chk) {
      final cur = table.rows[rowIdx].v[col.id] == 1;
      _undoStack.add(_UndoEntry(rowIdx, col.id, cur ? 1 : 0));
      ref.read(tablesProvider.notifier).updateCell(table.id, rowIdx, col.id, cur ? 0 : 1);
      return;
    }

    final initial = (table.rows[rowIdx].v[col.id] ?? '').toString();
    final ctrl = TextEditingController(text: initial);
    showAppModal(
      context: context,
      title: col.name,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: col.type == ColType.amt ? TextInputType.number : TextInputType.text,
            decoration: InputDecoration(
              hintText: col.type == ColType.img ? 'data:image/jpeg;base64,…' : 'Qiymat kiriting…',
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () {
              _undoStack.add(_UndoEntry(rowIdx, col.id, initial));
              ref.read(tablesProvider.notifier).updateCell(table.id, rowIdx, col.id, ctrl.text);
              Navigator.of(context).pop();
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
    final table = tables.where((e) => e.id == widget.tableId).firstOrNull;
    if (table == null) {
      return Center(child: Text('Jadval topilmadi', style: TextStyle(color: t.mu)));
    }

    final visCols = table.cols.where((c) => c.visible).toList();
    var rows = table.rows.where((r) {
      if (_search.isNotEmpty &&
          !r.v.values.any((val) => val.toString().toLowerCase().contains(_search))) {
        return false;
      }
      if (_filterColId != null && _filterVal.isNotEmpty) {
        final v = (r.v[_filterColId] ?? '').toString().toLowerCase();
        if (!v.contains(_filterVal.toLowerCase())) return false;
      }
      return true;
    }).toList();

    if (_sortColId != null) {
      rows.sort((a, b) {
        final va = (a.v[_sortColId] ?? '').toString();
        final vb = (b.v[_sortColId] ?? '').toString();
        final na = FormulaEngine.toNumber(va);
        final nb = FormulaEngine.toNumber(vb);
        final cmp = (na != null && nb != null) ? na.compareTo(nb) : va.compareTo(vb);
        return _sortAsc ? cmp : -cmp;
      });
    }

    final selCount = _selectedCount();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 38,
                  child: TextField(
                    onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
                    style: TextStyle(color: t.tx, fontSize: 13),
                    decoration: InputDecoration(
                      hintText: StringsUz.search,
                      hintStyle: TextStyle(color: t.mu, fontSize: 13),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                      filled: true,
                      fillColor: t.card,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: t.bd),
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                onPressed: _undoStack.isEmpty
                    ? null
                    : () {
                        final last = _undoStack.removeLast();
                        ref
                            .read(tablesProvider.notifier)
                            .updateCell(table.id, last.rowIdx, last.colId, last.prevValue);
                        setState(() {});
                      },
                icon: Icon(Icons.undo_rounded, color: _undoStack.isEmpty ? t.mu : t.ac),
              ),
              IconButton(
                onPressed: () {
                  final cid = 'c${table.cols.length + 1}';
                  final next = [...table.cols, TableCol(id: cid, name: 'Ustun ${table.cols.length + 1}')];
                  ref.read(tablesProvider.notifier).updateColumns(table.id, next);
                },
                icon: Icon(Icons.view_column_outlined, color: t.ac),
                tooltip: '+ Ustun',
              ),
              IconButton(
                onPressed: () => ref.read(tablesProvider.notifier).addRows(table.id, 10),
                icon: Icon(Icons.playlist_add_rounded, color: t.ac),
                tooltip: '+10 qator',
              ),
            ],
          ),
        ),
        if (selCount > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            color: t.ac.withValues(alpha: 0.14),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Text(
                    '$selCount ta katak tanlandi',
                    style: TextStyle(color: t.tx, fontWeight: FontWeight.w800, fontSize: 12.5),
                  ),
                  const SizedBox(width: 10),
                  TextButton(
                    onPressed: () {
                      final coords = _selectedCoords();
                      final vals = coords
                          .map((c) => (rows[c.row].v[visCols[c.col].id] ?? '').toString())
                          .join('\t');
                      Clipboard.setData(ClipboardData(text: vals));
                      showAppToast(context, 'Nusxalandi');
                    },
                    child: const Text('Nusxa'),
                  ),
                  TextButton(
                    onPressed: () async {
                      final data = await Clipboard.getData('text/plain');
                      final txt = data?.text ?? '';
                      if (txt.isEmpty) return;
                      for (final c in _selectedCoords()) {
                        await ref
                            .read(tablesProvider.notifier)
                            .updateCell(table.id, c.row, visCols[c.col].id, txt);
                      }
                    },
                    child: const Text('Joylash'),
                  ),
                  TextButton(
                    onPressed: () {
                      for (final c in _selectedCoords()) {
                        ref
                            .read(tablesProvider.notifier)
                            .setCellColor(table.id, c.row, visCols[c.col].id, '#FFE8C2');
                      }
                    },
                    child: const Text('Rang'),
                  ),
                  TextButton(
                    onPressed: () {
                      for (final c in _selectedCoords()) {
                        ref
                            .read(tablesProvider.notifier)
                            .updateCell(table.id, c.row, visCols[c.col].id, '');
                      }
                    },
                    child: const Text('Tozalash'),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _selStart = null;
                      _selEnd = null;
                    }),
                    child: const Text('Bekor'),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: TableView.builder(
            pinnedRowCount: 1,
            pinnedColumnCount: 1,
            rowCount: rows.length + 1,
            columnCount: visCols.length + 1,
            columnBuilder: (colIdx) {
              final w = colIdx == 0 ? 48.0 : visCols[colIdx - 1].width;
              return TableSpan(extent: FixedTableSpanExtent(w));
            },
            rowBuilder: (rowIdx) {
              return TableSpan(extent: FixedTableSpanExtent(table.compact ? 34 : 42));
            },
            cellBuilder: (context, vicinity) {
              final r = vicinity.row;
              final c = vicinity.column;

              if (r == 0 && c == 0) {
                return TableViewCell(
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: t.card,
                      border: Border.all(color: t.bd, width: 0.6),
                    ),
                    child: Text('#', style: TextStyle(color: t.mu, fontWeight: FontWeight.w800)),
                  ),
                );
              }
              if (r == 0) {
                final col = visCols[c - 1];
                return TableViewCell(
                  child: GestureDetector(
                    onTap: () => _editColumnSheet(table, col),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(
                        color: t.card,
                        border: Border.all(color: t.bd, width: 0.6),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              col.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: t.tx, fontWeight: FontWeight.w800, fontSize: 13),
                            ),
                          ),
                          if (_sortColId == col.id)
                            Icon(_sortAsc ? Icons.arrow_upward : Icons.arrow_downward, size: 14, color: t.ac),
                        ],
                      ),
                    ),
                  ),
                );
              }
              if (c == 0) {
                return TableViewCell(
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: t.card,
                      border: Border.all(color: t.bd, width: 0.6),
                    ),
                    child: Text('$r', style: TextStyle(color: t.mu, fontSize: 12)),
                  ),
                );
              }

              final rowIdx = r - 1;
              final colIdx = c - 1;
              final col = visCols[colIdx];
              final row = rows[rowIdx];
              final rawVal = row.v[col.id];
              final selected = _inSelection(rowIdx, colIdx);
              final fillHex = row.bg[col.id];
              Color cellBg = t.bg;
              if (selected) {
                cellBg = t.ac.withValues(alpha: 0.22);
              } else if (fillHex != null && fillHex.startsWith('#') && fillHex.length == 7) {
                cellBg = Color(int.parse('FF${fillHex.substring(1)}', radix: 16));
              }

              Widget cellChild;
              if (col.type == ColType.chk) {
                cellChild = Icon(
                  rawVal == 1 ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                  color: rawVal == 1 ? t.ac : t.mu,
                  size: 20,
                );
              } else if (col.type == ColType.img && rawVal != null && rawVal.toString().contains('base64,')) {
                try {
                  final bytes = base64Decode(rawVal.toString().split('base64,').last);
                  cellChild = Image.memory(bytes, height: 34, fit: BoxFit.contain);
                } catch (_) {
                  cellChild = const Icon(Icons.broken_image_outlined, size: 18);
                }
              } else {
                final displayText = col.type == ColType.fx
                    ? FormulaEngine.evaluate(col.formula ?? rawVal?.toString() ?? '', rows, visCols, rowIdx)
                    : (col.type == ColType.amt ? FormulaEngine.formatAmount(rawVal) : (rawVal ?? '').toString());
                cellChild = Text(
                  displayText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.tx,
                    fontSize: 13,
                    fontWeight: col.bold ? FontWeight.w700 : FontWeight.w500,
                    fontStyle: col.italic ? FontStyle.italic : FontStyle.normal,
                  ),
                );
              }

              return TableViewCell(
                child: GestureDetector(
                  onTap: () {
                    if (_selStart != null) {
                      setState(() => _selEnd = CellCoord(rowIdx, colIdx));
                    } else {
                      _editCell(table, rowIdx, col);
                    }
                  },
                  onLongPress: () {
                    setState(() {
                      _selStart = CellCoord(rowIdx, colIdx);
                      _selEnd = CellCoord(rowIdx, colIdx);
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    alignment: col.type == ColType.chk
                        ? Alignment.center
                        : (col.align == 'right' || col.type == ColType.amt
                            ? Alignment.centerRight
                            : Alignment.centerLeft),
                    decoration: BoxDecoration(
                      color: cellBg,
                      border: Border.all(
                        color: selected ? t.ac : t.bd,
                        width: selected ? 1.4 : 0.5,
                      ),
                    ),
                    child: cellChild,
                  ),
                ),
              );
            },
          ),
        ),
        Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: t.card,
            border: Border(top: BorderSide(color: t.bd)),
          ),
          child: Row(
            children: [
              Text('Jami:', style: TextStyle(color: t.mu, fontWeight: FontWeight.w800, fontSize: 12.5)),
              const SizedBox(width: 10),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: visCols
                        .where((c) => c.type == ColType.amt)
                        .map((c) => Padding(
                              padding: const EdgeInsets.only(right: 14),
                              child: Text(
                                '${c.name}: ${FormulaEngine.formatAmount(FormulaEngine.sumColumn(rows, c))}',
                                style: TextStyle(color: t.ac, fontWeight: FontWeight.w800, fontSize: 12.5),
                              ),
                            ))
                        .toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
