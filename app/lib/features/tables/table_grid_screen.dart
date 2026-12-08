import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/router.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/widgets/modal_sheet.dart';
import 'formula_engine.dart';
import 'table_models.dart';
import 'tables_list_screen.dart';

class _UndoEntry {
  final int rowIdx; // jadvaldagi asl qator indeksi
  final String colId;
  final dynamic prevValue;
  const _UndoEntry(this.rowIdx, this.colId, this.prevValue);
}

const Map<ColType, String> _kTypeNames = {
  ColType.text: 'Matn',
  ColType.amt: 'Son / summa',
  ColType.date: 'Sana',
  ColType.chk: 'Belgi (✓)',
  ColType.img: 'Rasm',
  ColType.fx: 'Formula',
  ColType.opt: 'Tanlov',
};

const List<String> _kFillColors = [
  '#7A5C2E',
  '#2E6B4A',
  '#2E5A8A',
  '#8A3A55',
  '#6E6E2A',
];

bool _isOn(dynamic v) => v == 1 || v == true || v == '1' || v == 'true';

/// Jadval — asl `block-04.js` ko'rinishida: butun ekran, tepada sarlavha,
/// pinned sarlavha qatori va qator raqamlari, pastda Σ jami qatori,
/// eng o'ng chekkada "+" (ustun qo'shish), pastki panelda "+" (qator qo'shish).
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
  double _zoom = 1.0;

  final ScrollController _hCtrl = ScrollController();
  final ScrollController _vCtrl = ScrollController();
  final ScrollController _fCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _hCtrl.addListener(_syncFooter);
  }

  void _syncFooter() {
    if (!_hCtrl.hasClients || !_fCtrl.hasClients) return;
    final max = _fCtrl.position.maxScrollExtent;
    final o = _hCtrl.offset.clamp(0.0, max);
    if (_fCtrl.offset != o) _fCtrl.jumpTo(o);
  }

  @override
  void dispose() {
    _hCtrl.removeListener(_syncFooter);
    _hCtrl.dispose();
    _vCtrl.dispose();
    _fCtrl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- tanlash

  (int, int, int, int)? _selRect() {
    if (_selStart == null || _selEnd == null) return null;
    final a = _selStart!;
    final b = _selEnd!;
    return (
      a.row < b.row ? a.row : b.row,
      a.row > b.row ? a.row : b.row,
      a.col < b.col ? a.col : b.col,
      a.col > b.col ? a.col : b.col,
    );
  }

  bool _inSelection(int r, int c) {
    final s = _selRect();
    if (s == null) return false;
    return r >= s.$1 && r <= s.$2 && c >= s.$3 && c <= s.$4;
  }

  int _selectedCount() {
    final s = _selRect();
    if (s == null) return 0;
    return (s.$2 - s.$1 + 1) * (s.$4 - s.$3 + 1);
  }

  void _clearSel() => setState(() {
        _selStart = null;
        _selEnd = null;
      });

  // ------------------------------------------------------------- yordamchi

  String _fmtDate(dynamic raw) {
    final s = (raw ?? '').toString();
    final m = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(s);
    if (m == null) return s;
    final yy = (int.parse(m.group(1)!) % 100).toString().padLeft(2, '0');
    return '${int.parse(m.group(2)!)}/${int.parse(m.group(3)!)}/$yy';
  }

  String _plain(TableCol col, dynamic v) {
    if (col.type == ColType.chk) return _isOn(v) ? '1' : '0';
    return (v ?? '').toString();
  }

  dynamic _coerce(TableCol col, String text) {
    if (col.type == ColType.chk) {
      final s = text.trim().toLowerCase();
      return (s == '1' || s == 'true' || s == '✓') ? 1 : 0;
    }
    return text;
  }

  Future<void> _setCell(TableModel table, int origIdx, TableCol col, dynamic value) async {
    if (origIdx < 0 || origIdx >= table.rows.length) return;
    _undoStack.add(_UndoEntry(origIdx, col.id, table.rows[origIdx].v[col.id]));
    if (_undoStack.length > 200) _undoStack.removeAt(0);
    await ref.read(tablesProvider.notifier).updateCell(table.id, origIdx, col.id, value);
  }

  TableModel? _current() =>
      ref.read(tablesProvider).where((e) => e.id == widget.tableId).firstOrNull;

  Future<void> _undo() async {
    if (_undoStack.isEmpty) return;
    final last = _undoStack.removeLast();
    final table = _current();
    if (table == null) return;
    await ref.read(tablesProvider.notifier).updateCell(table.id, last.rowIdx, last.colId, last.prevValue);
    if (mounted) setState(() {});
  }

  Future<void> _addRows(TableModel table, int n) async {
    await ref.read(tablesProvider.notifier).addRows(table.id, n);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_vCtrl.hasClients) _vCtrl.jumpTo(_vCtrl.position.maxScrollExtent);
    });
  }

  // ---------------------------------------------------------------- oynalar

  void _addColumnSheet(TableModel table) {
    final nameCtrl = TextEditingController(text: 'Ustun ${table.cols.length + 1}');
    var type = ColType.chk;
    showAppModal(
      context: context,
      title: '+ Ustun',
      child: StatefulBuilder(
        builder: (ctx, setS) {
          final t = ctx.tokens;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Ustun nomi')),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  for (final e in _kTypeNames.entries)
                    ChoiceChip(
                      label: Text(e.value),
                      selected: type == e.key,
                      selectedColor: t.ac,
                      labelStyle: TextStyle(
                        color: type == e.key ? t.onAc : t.tx,
                        fontWeight: FontWeight.w700,
                      ),
                      onSelected: (_) => setS(() => type = e.key),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  final name = nameCtrl.text.trim().isEmpty ? 'Ustun' : nameCtrl.text.trim();
                  final w = switch (type) {
                    ColType.chk => 44.0,
                    ColType.date => 76.0,
                    ColType.amt => 84.0,
                    _ => 110.0,
                  };
                  final col = TableCol(
                    id: 'c${DateTime.now().millisecondsSinceEpoch}',
                    name: name,
                    type: type,
                    width: w,
                  );
                  await ref.read(tablesProvider.notifier).updateColumns(table.id, [...table.cols, col]);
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

  void _editColumnSheet(TableModel table, TableCol col) {
    final nameCtrl = TextEditingController(text: col.name);
    final fxCtrl = TextEditingController(text: col.formula ?? '');
    var type = col.type;
    var width = col.width;
    var bold = col.bold;
    var italic = col.italic;
    var align = col.align;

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
                items: [
                  for (final e in _kTypeNames.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setS(() => type = v ?? ColType.text),
              ),
              if (type == ColType.fx)
                TextField(
                  controller: fxCtrl,
                  decoration: const InputDecoration(labelText: 'Formula (masalan =A1+B1)'),
                ),
              Slider(
                value: width.clamp(30, 260).toDouble(),
                min: 30,
                max: 260,
                onChanged: (v) => setS(() => width = v),
              ),
              Row(
                children: [
                  Checkbox(value: bold, onChanged: (v) => setS(() => bold = v ?? false)),
                  const Text('Qalin'),
                  const SizedBox(width: 8),
                  Checkbox(value: italic, onChanged: (v) => setS(() => italic = v ?? false)),
                  const Text('Qiya'),
                  const Spacer(),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 'left', icon: Icon(Icons.format_align_left, size: 16)),
                      ButtonSegment(value: 'center', icon: Icon(Icons.format_align_center, size: 16)),
                      ButtonSegment(value: 'right', icon: Icon(Icons.format_align_right, size: 16)),
                    ],
                    selected: {align},
                    onSelectionChanged: (s) => setS(() => align = s.first),
                  ),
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
                      child: const Text('A→Z'),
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
                      child: const Text('Z→A'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        await ref
                            .read(tablesProvider.notifier)
                            .updateColumns(table.id, table.cols.where((c) => c.id != col.id).toList());
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      child: Text(StringsUz.delete, style: TextStyle(color: ctx.tokens.rd)),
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
                              align: align,
                              formula: type == ColType.fx ? fxCtrl.text.trim() : c.formula,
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

  Future<void> _editCell(TableModel table, int origIdx, TableCol col) async {
    final cur = table.rows[origIdx].v[col.id];
    if (col.type == ColType.chk) {
      await _setCell(table, origIdx, col, _isOn(cur) ? 0 : 1);
      return;
    }
    if (col.type == ColType.fx) return;
    if (col.type == ColType.date) {
      var init = DateTime.now();
      final m = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch((cur ?? '').toString());
      if (m != null) {
        init = DateTime(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
      }
      final picked = await showDatePicker(
        context: context,
        initialDate: init,
        firstDate: DateTime(1990),
        lastDate: DateTime(2100),
      );
      if (picked != null) {
        final s =
            '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
        await _setCell(table, origIdx, col, s);
      }
      return;
    }
    if (col.type == ColType.opt && col.options.isNotEmpty) {
      if (!mounted) return;
      showAppModal(
        context: context,
        title: col.name,
        child: SizedBox(
          height: 300,
          child: ListView(
            children: [
              for (final o in ['', ...col.options])
                ListTile(
                  title: Text(o.isEmpty ? '—' : o),
                  onTap: () async {
                    Navigator.of(context).pop();
                    await _setCell(table, origIdx, col, o);
                  },
                ),
            ],
          ),
        ),
      );
      return;
    }

    final initial = (cur ?? '').toString();
    final ctrl = TextEditingController(text: initial);
    if (!mounted) return;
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
            onPressed: () async {
              Navigator.of(context).pop();
              await _setCell(table, origIdx, col, ctrl.text);
            },
            child: const Text(StringsUz.save),
          ),
        ],
      ),
    );
  }

  /// "≡" va pastdagi sozlash tugmasi: ko'rinish (zoom) va ustunlar.
  void _viewSheet() {
    showAppModal(
      context: context,
      title: 'Ko’rinish',
      child: StatefulBuilder(
        builder: (ctx, setS) {
          final table = _current();
          if (table == null) return const SizedBox.shrink();
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.zoom_out_rounded, size: 20),
                  Expanded(
                    child: Slider(
                      value: _zoom,
                      min: 0.6,
                      max: 1.6,
                      onChanged: (v) {
                        setState(() => _zoom = v);
                        setS(() {});
                      },
                    ),
                  ),
                  const Icon(Icons.zoom_in_rounded, size: 20),
                ],
              ),
              SizedBox(
                height: 280,
                child: ListView(
                  children: [
                    for (final c in table.cols)
                      SwitchListTile(
                        dense: true,
                        title: Text(c.name),
                        value: c.visible,
                        onChanged: (v) async {
                          await ref.read(tablesProvider.notifier).updateColumns(
                                table.id,
                                [for (final x in table.cols) x.id == c.id ? x.copyWith(visible: v) : x],
                              );
                          setS(() {});
                        },
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _filterSheet(TableModel table) {
    var colId = _filterColId ?? (table.cols.isNotEmpty ? table.cols.first.id : null);
    final ctrl = TextEditingController(text: _filterVal);
    showAppModal(
      context: context,
      title: 'Filtr',
      child: StatefulBuilder(
        builder: (ctx, setS) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              value: colId,
              decoration: const InputDecoration(labelText: 'Ustun'),
              items: [for (final c in table.cols) DropdownMenuItem(value: c.id, child: Text(c.name))],
              onChanged: (v) => setS(() => colId = v),
            ),
            TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Qiymat')),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      setState(() {
                        _filterColId = null;
                        _filterVal = '';
                      });
                      Navigator.of(ctx).pop();
                    },
                    child: const Text('Tozalash'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      setState(() {
                        _filterColId = colId;
                        _filterVal = ctrl.text.trim();
                      });
                      Navigator.of(ctx).pop();
                    },
                    child: const Text('Qo’llash'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _searchSheet() {
    final ctrl = TextEditingController(text: _search);
    showAppModal(
      context: context,
      title: StringsUz.search,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(hintText: 'Qidirish…')),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () {
              setState(() => _search = ctrl.text.trim().toLowerCase());
              Navigator.of(context).pop();
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _moreSheet(TableModel table) {
    showAppModal(
      context: context,
      title: table.name,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.undo_rounded),
            title: const Text('Ortga qaytarish'),
            enabled: _undoStack.isNotEmpty,
            onTap: () {
              Navigator.of(context).pop();
              _undo();
            },
          ),
          ListTile(
            leading: const Icon(Icons.search_rounded),
            title: const Text('Qidirish'),
            onTap: () {
              Navigator.of(context).pop();
              _searchSheet();
            },
          ),
          ListTile(
            leading: const Icon(Icons.view_column_outlined),
            title: const Text('+ Ustun'),
            onTap: () {
              Navigator.of(context).pop();
              _addColumnSheet(table);
            },
          ),
          ListTile(
            leading: const Icon(Icons.playlist_add_rounded),
            title: const Text('+10 qator'),
            onTap: () {
              Navigator.of(context).pop();
              _addRows(table, 10);
            },
          ),
          ListTile(
            leading: const Icon(Icons.filter_alt_off_outlined),
            title: const Text('Qidiruv, filtr va saralashni tozalash'),
            onTap: () {
              setState(() {
                _search = '';
                _filterColId = null;
                _filterVal = '';
                _sortColId = null;
              });
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }

  void _colorSheet(TableModel table, List<int> idxs, List<TableCol> visCols) {
    final s = _selRect();
    if (s == null) return;
    Future<void> apply(String? hex) async {
      for (var r = s.$1; r <= s.$2; r++) {
        for (var c = s.$3; c <= s.$4; c++) {
          if (r >= idxs.length || c >= visCols.length) continue;
          await ref.read(tablesProvider.notifier).setCellColor(table.id, idxs[r], visCols[c].id, hex);
        }
      }
    }

    showAppModal(
      context: context,
      title: 'Rang',
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final hex in _kFillColors)
            GestureDetector(
              onTap: () {
                Navigator.of(context).pop();
                apply(hex);
              },
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Color(int.parse('FF${hex.substring(1)}', radix: 16)),
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          GestureDetector(
            onTap: () {
              Navigator.of(context).pop();
              apply(null);
            },
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border.all(color: context.tokens.bd),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.format_color_reset_rounded),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------- tanlangan amallar

  Future<void> _copySel(List<int> idxs, List<TableRowModel> rows, List<TableCol> visCols) async {
    final s = _selRect();
    if (s == null) return;
    final lines = <String>[];
    for (var r = s.$1; r <= s.$2 && r < rows.length; r++) {
      final cells = <String>[];
      for (var c = s.$3; c <= s.$4 && c < visCols.length; c++) {
        cells.add(_plain(visCols[c], rows[r].v[visCols[c].id]));
      }
      lines.add(cells.join('\t'));
    }
    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    if (mounted) showAppToast(context, 'Nusxalandi');
  }

  Future<void> _pasteSel(TableModel table, List<int> idxs, List<TableCol> visCols) async {
    final s = _selRect();
    if (s == null) return;
    final data = await Clipboard.getData('text/plain');
    final txt = data?.text ?? '';
    if (txt.isEmpty) return;
    final grid = txt.replaceAll('\r', '').split('\n').map((l) => l.split('\t')).toList();
    if (grid.isNotEmpty && grid.last.length == 1 && grid.last.first.isEmpty) grid.removeLast();
    for (var i = 0; i < grid.length; i++) {
      for (var j = 0; j < grid[i].length; j++) {
        final r = s.$1 + i;
        final c = s.$3 + j;
        if (r >= idxs.length || c >= visCols.length) continue;
        await _setCell(table, idxs[r], visCols[c], _coerce(visCols[c], grid[i][j]));
      }
    }
  }

  Future<void> _clearSelValues(TableModel table, List<int> idxs, List<TableCol> visCols) async {
    final s = _selRect();
    if (s == null) return;
    for (var r = s.$1; r <= s.$2; r++) {
      for (var c = s.$3; c <= s.$4; c++) {
        if (r >= idxs.length || c >= visCols.length) continue;
        await _setCell(table, idxs[r], visCols[c], visCols[c].type == ColType.chk ? 0 : '');
      }
    }
  }

  // ------------------------------------------------------------------ qurish

  Widget _check(AppTokens t, bool on, double z) {
    final size = 18 * z;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: on ? t.ac : t.bg,
        borderRadius: BorderRadius.circular(5 * z),
        border: Border.all(color: on ? t.ac : t.bd, width: 1),
      ),
      child: on ? Icon(Icons.check_rounded, size: 14 * z, color: t.bg) : null,
    );
  }

  String _sumText(TableCol col, List<TableRowModel> rows, List<TableCol> visCols) {
    switch (col.type) {
      case ColType.chk:
        var n = 0;
        for (final r in rows) {
          if (_isOn(r.v[col.id])) n++;
        }
        return '$n';
      case ColType.amt:
        return FormulaEngine.formatAmount(FormulaEngine.sumColumn(rows, col));
      case ColType.fx:
        if (rows.length > 3000) return '';
        var sum = 0.0;
        var any = false;
        for (var i = 0; i < rows.length; i++) {
          final v = FormulaEngine.toNumber(
              FormulaEngine.evaluate(col.formula ?? '', rows, visCols, i));
          if (v != null) {
            sum += v;
            any = true;
          }
        }
        return any ? FormulaEngine.formatAmount(sum) : '';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final tables = ref.watch(tablesProvider);
    final table = tables.where((e) => e.id == widget.tableId).firstOrNull;
    if (table == null) {
      return Center(child: Text('Jadval topilmadi', style: TextStyle(color: t.mu)));
    }

    final z = _zoom;
    final rowH = (table.compact ? 26.0 : 32.0) * z;
    final headH = 30.0 * z;
    final footH = 28.0 * z;
    final numW = 40.0 * z;
    final addW = 40.0 * z;
    final fs = 12.0 * z;

    final visCols = table.cols.where((c) => c.visible).toList();

    // Ko'rinadigan qatorlar (asl indekslari bilan).
    final idxs = <int>[];
    for (var i = 0; i < table.rows.length; i++) {
      final r = table.rows[i];
      if (_search.isNotEmpty && !r.v.values.any((val) => val.toString().toLowerCase().contains(_search))) {
        continue;
      }
      if (_filterColId != null && _filterVal.isNotEmpty) {
        final v = (r.v[_filterColId] ?? '').toString().toLowerCase();
        if (!v.contains(_filterVal.toLowerCase())) continue;
      }
      idxs.add(i);
    }
    if (_sortColId != null) {
      idxs.sort((a, b) {
        final va = (table.rows[a].v[_sortColId] ?? '').toString();
        final vb = (table.rows[b].v[_sortColId] ?? '').toString();
        final na = FormulaEngine.toNumber(va);
        final nb = FormulaEngine.toNumber(vb);
        final cmp = (na != null && nb != null) ? na.compareTo(nb) : va.compareTo(vb);
        return _sortAsc ? cmp : -cmp;
      });
    }
    final rows = [for (final i in idxs) table.rows[i]];
    final selCount = _selectedCount();
    final filterOn = _filterColId != null && _filterVal.isNotEmpty;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    TableViewCell box({
      required Widget child,
      Color? color,
      Alignment alignment = Alignment.center,
      bool selected = false,
      EdgeInsets padding = EdgeInsets.zero,
    }) {
      return TableViewCell(
        child: Container(
          padding: padding,
          alignment: alignment,
          decoration: BoxDecoration(
            color: color ?? t.card,
            border: Border.all(color: selected ? t.ac : t.bd, width: selected ? 1.4 : 0.5),
          ),
          child: child,
        ),
      );
    }

    final addColIdx = visCols.length + 1;

    return Column(
      children: [
        // Sarlavha (asl ko'rinishdagidek katta).
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 16, 6),
          child: Row(
            children: [
              IconButton(
                onPressed: () => ref.read(navProvider.notifier).backApp(),
                icon: Icon(Icons.arrow_back_rounded, color: t.tx),
              ),
              Expanded(
                child: Text(
                  table.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.tx, fontSize: 24, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: TableView.builder(
            verticalDetails: ScrollableDetails.vertical(controller: _vCtrl),
            horizontalDetails: ScrollableDetails.horizontal(controller: _hCtrl),
            pinnedRowCount: 1,
            pinnedColumnCount: 1,
            rowCount: rows.length + 1,
            columnCount: visCols.length + 2,
            columnBuilder: (ci) {
              final w = ci == 0 ? numW : (ci == addColIdx ? addW : visCols[ci - 1].width * z);
              return TableSpan(extent: FixedTableSpanExtent(w));
            },
            rowBuilder: (ri) => TableSpan(extent: FixedTableSpanExtent(ri == 0 ? headH : rowH)),
            cellBuilder: (context, vicinity) {
              final r = vicinity.row;
              final c = vicinity.column;

              // Yuqori chap: ≡
              if (r == 0 && c == 0) {
                return TableViewCell(
                  child: GestureDetector(
                    onTap: _viewSheet,
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: t.bg, border: Border.all(color: t.bd, width: 0.5)),
                      child: Icon(Icons.menu_rounded, size: 16 * z, color: t.mu),
                    ),
                  ),
                );
              }
              // Yuqori o'ng chekka: + (ustun qo'shish)
              if (r == 0 && c == addColIdx) {
                return TableViewCell(
                  child: GestureDetector(
                    onTap: () => _addColumnSheet(table),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: t.bg, border: Border.all(color: t.bd, width: 0.5)),
                      child: Icon(Icons.add_rounded, size: 18 * z, color: t.tx),
                    ),
                  ),
                );
              }
              // Ustun sarlavhasi
              if (r == 0) {
                final col = visCols[c - 1];
                return TableViewCell(
                  child: GestureDetector(
                    onTap: () => _editColumnSheet(table, col),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: t.bg, border: Border.all(color: t.bd, width: 0.5)),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              col.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: t.tx, fontWeight: FontWeight.w700, fontSize: fs),
                            ),
                          ),
                          if (_sortColId == col.id)
                            Icon(_sortAsc ? Icons.arrow_upward : Icons.arrow_downward,
                                size: 11 * z, color: t.ac),
                        ],
                      ),
                    ),
                  ),
                );
              }
              // Qator raqami
              if (c == 0) {
                return box(
                  color: t.card,
                  child: Text('${idxs[r - 1] + 1}', style: TextStyle(color: t.mu, fontSize: fs * 0.95)),
                );
              }
              // O'ng chekka bo'sh ustun
              if (c == addColIdx) {
                return box(color: t.bg, child: const SizedBox.shrink());
              }

              final rowIdx = r - 1;
              final colIdx = c - 1;
              final origIdx = idxs[rowIdx];
              final col = visCols[colIdx];
              final row = rows[rowIdx];
              final rawVal = row.v[col.id];
              final selected = _inSelection(rowIdx, colIdx);
              final fillHex = row.bg[col.id];
              Color cellBg = t.card;
              if (selected) {
                cellBg = Color.alphaBlend(t.ac.withValues(alpha: 0.25), t.card);
              } else if (fillHex != null && fillHex.startsWith('#') && fillHex.length == 7) {
                cellBg = Color(int.parse('FF${fillHex.substring(1)}', radix: 16));
              }

              Widget cellChild;
              var alignment = Alignment.centerLeft;
              if (col.type == ColType.chk) {
                cellChild = _check(t, _isOn(rawVal), z);
                alignment = Alignment.center;
              } else if (col.type == ColType.img && rawVal != null && rawVal.toString().contains('base64,')) {
                try {
                  final bytes = base64Decode(rawVal.toString().split('base64,').last);
                  cellChild = Image.memory(bytes, height: rowH - 4, fit: BoxFit.contain);
                } catch (_) {
                  cellChild = const Icon(Icons.broken_image_outlined, size: 16);
                }
                alignment = Alignment.center;
              } else {
                final String displayText;
                if (col.type == ColType.fx) {
                  displayText = FormulaEngine.evaluate(col.formula ?? rawVal?.toString() ?? '', rows, visCols, rowIdx);
                } else if (col.type == ColType.amt) {
                  displayText = FormulaEngine.formatAmount(rawVal);
                } else if (col.type == ColType.date) {
                  displayText = _fmtDate(rawVal);
                } else {
                  displayText = (rawVal ?? '').toString();
                }
                cellChild = Text(
                  displayText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.tx,
                    fontSize: fs,
                    fontWeight: (col.bold || col.type == ColType.date) ? FontWeight.w700 : FontWeight.w500,
                    fontStyle: col.italic ? FontStyle.italic : FontStyle.normal,
                  ),
                );
                if (col.type == ColType.date || col.align == 'center') {
                  alignment = Alignment.center;
                } else if (col.align == 'right' || col.type == ColType.amt) {
                  alignment = Alignment.centerRight;
                }
              }

              return TableViewCell(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (_selStart != null) {
                      setState(() => _selEnd = CellCoord(rowIdx, colIdx));
                    } else {
                      _editCell(table, origIdx, col);
                    }
                  },
                  onLongPress: () {
                    setState(() {
                      _selStart = CellCoord(rowIdx, colIdx);
                      _selEnd = CellCoord(rowIdx, colIdx);
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: alignment,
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

        // Tanlash paneli
        if (selCount > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            color: Color.alphaBlend(t.ac.withValues(alpha: 0.16), t.bg),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Text('$selCount ta', style: TextStyle(color: t.tx, fontWeight: FontWeight.w800, fontSize: 12.5)),
                  TextButton(onPressed: () => _copySel(idxs, rows, visCols), child: const Text('Nusxa')),
                  TextButton(onPressed: () => _pasteSel(table, idxs, visCols), child: const Text('Joylash')),
                  TextButton(onPressed: () => _colorSheet(table, idxs, visCols), child: const Text('Rang')),
                  TextButton(
                      onPressed: () => _clearSelValues(table, idxs, visCols), child: const Text('Tozalash')),
                  TextButton(onPressed: _clearSel, child: const Text('Bekor')),
                ],
              ),
            ),
          ),

        // Σ jami qatori (pastda qotirilgan)
        Container(
          height: footH,
          decoration: BoxDecoration(color: t.bg, border: Border(top: BorderSide(color: t.bd))),
          child: Row(
            children: [
              SizedBox(
                width: numW,
                child: Center(child: Text('Σ', style: TextStyle(color: t.mu, fontSize: fs, fontWeight: FontWeight.w700))),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: _fCtrl,
                  scrollDirection: Axis.horizontal,
                  physics: const NeverScrollableScrollPhysics(),
                  child: Row(
                    children: [
                      for (final col in visCols)
                        SizedBox(
                          width: col.width * z,
                          child: Center(
                            child: Text(
                              _sumText(col, rows, visCols),
                              maxLines: 1,
                              overflow: TextOverflow.clip,
                              style: TextStyle(color: t.tx, fontSize: fs, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      SizedBox(width: addW),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Pastki panel: sozlash · filtr · + qator · ulashish · yana
        Container(
          color: t.bg,
          padding: EdgeInsets.only(bottom: bottomInset),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              IconButton(
                iconSize: 28,
                onPressed: _viewSheet,
                icon: Icon(Icons.tune_rounded, color: t.tx),
              ),
              IconButton(
                iconSize: 28,
                onPressed: () => _filterSheet(table),
                icon: Icon(Icons.filter_alt_outlined, color: filterOn ? t.ac : t.tx),
              ),
              GestureDetector(
                onLongPress: () => _addRows(table, 10),
                child: IconButton(
                  iconSize: 34,
                  onPressed: () => _addRows(table, 1),
                  icon: Icon(Icons.add_rounded, color: t.tx),
                  tooltip: '+ Qator (uzoq bosish: +10)',
                ),
              ),
              IconButton(
                iconSize: 28,
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: table.toCsv()));
                  showAppToast(context, 'CSV buferga nusxalandi');
                },
                icon: Icon(Icons.share_outlined, color: t.tx),
              ),
              IconButton(
                iconSize: 28,
                onPressed: () => _moreSheet(table),
                icon: Icon(Icons.more_vert_rounded, color: t.tx),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
