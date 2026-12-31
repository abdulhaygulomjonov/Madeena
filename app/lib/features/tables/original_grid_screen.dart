import '../../core/user_error.dart';
import '../../core/app_log.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/storage/original_import.dart';
import 'fast_grid.dart';
import 'original_common.dart';
import 'original_text.dart';
import '../../app/l10n/strings_ui.dart';

part 'original_grid_helpers.dart';
part 'original_grid_menus.dart';
part 'original_grid_row_form.dart';

class OriginalGridScreen extends StatefulWidget {
  final Map<String, dynamic> env;
  final Map<String, dynamic> table;
  final VoidCallback? onSaved;
  const OriginalGridScreen(this.env, this.table, {this.onSaved, super.key});
  @override
  State<OriginalGridScreen> createState() => _GridState();
}

class _GridState extends State<OriginalGridScreen> with WidgetsBindingObserver {
  Map<String, dynamic> get t => widget.table;
  List get allCols => t['cols'] as List;
  List get rows => t['rows'] as List;
  List get cols => _colsCache ??= allCols.where((c) => c['vis'] != false).toList();

  /// Og'ir hisoblar keshi: faqat ma'lumot yoki qidiruv o'zgarganda tozalanadi.
  List? _colsCache;
  List<_ViewRow>? _viewCache;
  List<String>? _sumCache;
  final _fxTexts = <(int, int), String>{};

  void _invalidate() {
    _colsCache = null;
    _viewCache = null;
    _sumCache = null;
    _fxTexts.clear();
  }

  /// Tanlov: ko'rinayotgan qator/ustun indekslari.
  math.Point<int>? _from, _to;
  final _scroll = FastGridController();
  String _query = '';
  bool _searching = false;

  Timer? _posTimer, _saveTimer, _queryTimer;
  ScaffoldMessengerState? _messenger;
  String get _posKey => 'grid-pos-${t['id'] ?? t['n']}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_posDebounced);
    _restorePos();
  }

  void _posDebounced() {
    _posTimer?.cancel();
    _posTimer = Timer(const Duration(milliseconds: 400), _savePos);
  }

  Future<void> _savePos() async {
    final y = _scroll.offset.dy, x = _scroll.offset.dx;
    final key = _posKey;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setDouble('$key-y', y);
      await sp.setDouble('$key-x', x);
    } catch (err, stack) { AppLog.error(err, stack); }
  }

  /// Jadval ochilganda oxirgi turgan joyga qaytadi; birinchi marta bo'lsa
  /// ma'lumot kiritilgan oxirgi qatorga boradi.
  Future<void> _restorePos() async {
    double? y, x;
    try {
      final sp = await SharedPreferences.getInstance();
      y = sp.getDouble('$_posKey-y');
      x = sp.getDouble('$_posKey-x');
    } catch (err, stack) { AppLog.error(err, stack); }
    if (y == null) {
      var last = -1;
      for (var i = 0; i < rows.length; i++) {
        final v = (rows[i] as Map)['v'];
        if (v is Map && v.length > 1) last = i;
      }
      if (last > 3) {
        final z = _zoom;
        final rowH = (t['cfg']?['rh'] == 'c' ? 34.0 : 46.0) * z;
        y = (last - 3) * rowH;
      }
    }
    if (y == null || !mounted) return;
    _scroll.jumpTo(Offset(x ?? 0, y));
  }

  @override
  void dispose() {
    _posTimer?.cancel();
    _queryTimer?.cancel();
    _savePos();
    _flush();
    WidgetsBinding.instance.removeObserver(this);
    _scroll.removeListener(_posDebounced);
    _scroll.dispose();
    super.dispose();
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _flush();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.of(context);
  }

  /// Kutayotgan o'zgarishlarni diskka yozadi.
  Future<void> _flush() async {
    if (_saveTimer == null) return;
    _saveTimer!.cancel();
    _saveTimer = null;
    final now = DateTime.now().millisecondsSinceEpoch;
    widget.env['u'] = now;
    final data = widget.env['data'];
    if (data is Map) data['u'] = now;
    // Ikkala chaqiruv ketma-ket (await'siz) bo'lgani uchun bitta yozuvga birlashadi.
    widget.onSaved?.call();
    try {
      await saveWork(widget.env);
    } catch (e, st) {
      AppLog.error(e, st, 'grid_save');
      _messenger?.showSnackBar(SnackBar(
        content: Text('${UiStr.errSave}. ${userError(e)}'),
        action: SnackBarAction(
          label: UiStr.qaytaUrinish,
          onPressed: () => saveWork(widget.env).catchError((Object e, StackTrace st) {
            AppLog.error(e, st, 'grid_save');
          }),
        ),
      ));
    }
  }

  /// Har jadvalning o'z masshtabi; tanlanmagan bo'lsa avvalgi umumiy qiymat.
  double get _zoom => ((t['gz'] ?? widget.env['gz']) as num?)?.toDouble() ?? 1;

  Future<void> _change(VoidCallback edit) async {
    if (!mounted) return;
    setState(() {
      edit();
      _invalidate();
    });
    t['m'] = DateTime.now().millisecondsSinceEpoch;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 800), _flush);
  }

  void _say(String text, {VoidCallback? undo}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        duration: Duration(seconds: undo == null ? 2 : 6),
        action: undo == null ? null : SnackBarAction(label: UiStr.sQaytarish, onPressed: undo),
      ));
  }

  Map? _col(dynamic id) {
    for (final c in allCols) {
      if (c['id'] == id) return c as Map;
    }
    return null;
  }

  /// visRows: filtr, qidiruv, saralash.
  List<_ViewRow> _view() => _viewCache ??= _buildView();

  List<_ViewRow> _buildView() {
    var out = [for (var i = 0; i < rows.length; i++) _ViewRow(rows[i] as Map, i)];
    final f = t['f'] as Map?;
    final fc = f == null ? null : _col(f['c']);
    if (fc != null) {
      out = out.where((o) {
        final v = o.r['v']['${fc['id']}'];
        if (fc['t'] == 'check') return '${f!['v']}' == '1' ? jsTruthy(v) : !jsTruthy(v);
        return '${v ?? ''}'.toLowerCase().contains('${f!['v']}'.toLowerCase());
      }).toList();
    }
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      out = out
          .where((o) => allCols.any((c) =>
              c['t'] != 'check' && c['t'] != 'image' && '${o.r['v']['${c['id']}'] ?? ''}'.toLowerCase().contains(q)))
          .toList();
    }
    final s = t['s'] as Map?;
    final sc = s == null ? null : _col(s['c']);
    if (sc != null) {
      final dir = s!['asc'] == true ? 1 : -1;
      // Saralash kaliti har qator uchun bir marta hisoblanadi.
      final keys = <int, (String, num?)>{};
      for (final o in out) {
        final u = '${sc['t'] == 'formula' ? fxValue(t, o.r, sc) ?? '' : o.r['v']['${sc['id']}'] ?? ''}';
        keys[o.index] = (u, num.tryParse(u));
      }
      final numeric = sc['t'] == 'amount' || sc['t'] == 'check';
      out.sort((a, b) {
        final (u, nu) = keys[a.index]!;
        final (w, nw) = keys[b.index]!;
        final res = numeric ? (nu ?? 0).compareTo(nw ?? 0) : (nu != null && nw != null ? nu.compareTo(nw) : u.compareTo(w));
        return res != 0 ? res * dir : a.index - b.index;
      });
    }
    return out;
  }

  // ---------- katak ----------
  Future<void> _tapCell(Map r, Map c) async {
    final id = '${c['id']}';
    final v = r['v'][id];
    void put(dynamic x) => _change(() => _setValue(r, id, x));
    switch (c['t']) {
      case 'formula':
        _say('Formula ustuni avtomatik hisoblanadi');
      case 'check':
        put(jsTruthy(v) ? null : 1);
      case 'image':
        final a = await pickMenu(context, '${c['n']}', {1: 'Rasm tanlash', 0: 'Tozalash'});
        if (a == 0) put(null);
        if (a == 1) {
          final url = await _pickImage();
          if (url != null) put(url);
        }
      case 'date':
        final a = await pickMenu(context, '${c['n']}', {1: 'Sana tanlash', 0: 'Tozalash'});
        if (!mounted || a == null) return;
        if (a == 0) return put(null);
        final d = await showDatePicker(
          context: context,
          initialDate: DateTime.tryParse('$v') ?? DateTime.now(),
          firstDate: DateTime(1900),
          lastDate: DateTime(2200),
        );
        if (d != null) put(isoDate(d));
      case 'select':
        final opts = (c['opts'] as List?) ?? const [];
        final i = await pickMenu(context, '${c['n']}', {
          for (var k = 0; k < opts.length; k++) k: '${opts[k]}',
          -1: 'Boshqa qiymat…',
          -2: 'Tozalash',
        });
        if (!mounted || i == null) return;
        if (i >= 0) return put(opts[i]);
        if (i == -2) return put(null);
        final other = await askText(context, '${c['n']}', '${v ?? ''}');
        if (other != null) put(other);
      default:
        final amount = c['t'] == 'amount';
        final s = await askText(context, '${c['n']}', '${v ?? ''}',
            keyboard: amount ? const TextInputType.numberWithOptions(decimal: true, signed: true) : null);
        if (s == null) return;
        if (!amount || s.isEmpty) return put(s);
        final n = num.tryParse(s.replaceAll(',', '.'));
        if (n != null) put(n);
    }
  }

  // ---------- tanlov ----------
  math.Rectangle<int>? get _rect =>
      _from == null ? null : math.Rectangle.fromPoints(_from!, _to!);

  bool _selected(int r, int c) {
    final q = _rect;
    return q != null && c >= q.left && c <= q.right && r >= q.top && r <= q.bottom;
  }

  void _select(int r1, int c1, int r2, int c2) => setState(() {
        _from = math.Point(c1, r1);
        _to = math.Point(c2, r2);
      });

  void _exitSelection() => setState(() => _from = _to = null);

  /// Tanlangan har bir katak uchun [edit], oxirida "Qaytarish".
  void _eachSelected(void Function(Map row, String col) edit, String done) {
    final q = _rect;
    if (q == null) return;
    final view = _view(), shown = cols;
    final snaps = <_Snap>[];
    _change(() {
      for (var r = q.top; r <= q.bottom && r < view.length; r++) {
        for (var c = q.left; c <= q.right && c < shown.length; c++) {
          final id = '${shown[c]['id']}';
          snaps.add(_Snap(view[r].r, id));
          edit(view[r].r, id);
        }
      }
    });
    _say(done, undo: () => _restore(snaps, const [], const []));
  }

  void _restore(List<_Snap> snaps, List addedRows, List addedCols) => _change(() {
        final dropRows = Set<dynamic>.identity()..addAll(addedRows);
        for (final o in snaps) {
          final v = o.row['v'] as Map;
          if (o.hadValue) {
            v[o.col] = o.value;
          } else {
            v.remove(o.col);
          }
          _setBg(o.row, o.col, o.hadBg ? o.bg : null);
        }
        if (dropRows.isNotEmpty) rows.removeWhere(dropRows.contains);
        allCols.removeWhere(addedCols.contains);
        _from = _to = null;
      });

  Future<void> _copy() async {
    final q = _rect;
    if (q == null) return;
    final view = _view(), shown = cols;
    final cells = <List<List<dynamic>>>[];
    final lines = <String>[];
    for (var r = q.top; r <= q.bottom && r < view.length; r++) {
      final row = view[r].r;
      final copied = <List<dynamic>>[];
      final texts = <String>[];
      for (var c = q.left; c <= q.right && c < shown.length; c++) {
        final col = shown[c] as Map;
        final id = '${col['id']}';
        final v = col['t'] == 'formula' ? fxValue(t, row, col) : row['v'][id];
        copied.add([v, col['t'], (row['bg'] as Map?)?[id]]);
        texts.add(col['t'] == 'check'
            ? (jsTruthy(v) ? 'TRUE' : 'FALSE')
            : (col['t'] == 'image' || v == null ? '' : quoteCell('$v', '\t')));
      }
      cells.add(copied);
      lines.add(texts.join('\t'));
    }
    _clip = _Clip(lines.join('\n'), cells);
    await Clipboard.setData(ClipboardData(text: _clip!.tsv));
    _say('${cells.length * (cells.isEmpty ? 0 : cells.first.length)} ta katak nusxalandi');
  }

  Future<void> _paste() async {
    final q = _rect;
    if (q == null) return;
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? _clip?.tsv ?? '';
    if (!mounted) return;
    if (text.isEmpty) return _say('Bufer bo\'sh');
    var matrix = parseDelimited(text, '\t');
    if (matrix.isEmpty) matrix = [[text]];
    final rich = _clip != null && _clip!.tsv == text ? _clip!.cells : null;
    final h = matrix.length;
    final w = math.max(1, matrix.map((r) => r.length).reduce(math.max));
    final selH = q.height + 1, selW = q.width + 1;
    final outH = selH > h && selH % h == 0 ? selH : h;
    final outW = selW > w && selW % w == 0 ? selW : w;
    final view = [for (final o in _view()) o.r];
    final shown = List<dynamic>.from(cols);
    final snaps = <_Snap>[];
    final addedRows = <dynamic>[], addedCols = <dynamic>[];
    await _change(() {
      while (view.length < q.top + outH) {
        final row = blankRow(t);
        rows.add(row);
        view.add(row);
        addedRows.add(row);
      }
      while (shown.length < q.left + outW) {
        final col = <String, dynamic>{'id': newId(), 'n': 'Ustun ${allCols.length + 1}', 't': 'text', 'w': 1.6};
        allCols.add(col);
        shown.add(col);
        addedCols.add(col);
      }
      for (var i = 0; i < outH; i++) {
        final row = view[q.top + i];
        for (var j = 0; j < outW; j++) {
          final col = shown[q.left + j] as Map;
          if (col['t'] == 'formula') continue;
          final k = j % w;
          final source = matrix[i % h];
          final x = rich != null && i % h < rich.length && k < rich[i % h].length ? rich[i % h][k] : null;
          final id = '${col['id']}';
          dynamic value;
          if (x != null && x[1] == col['t']) {
            value = x[0];
          } else if (col['t'] == 'image') {
            continue;
          } else if (x != null) {
            value = convertText(col, x[1] == 'image' ? '' : '${x[0] ?? ''}');
          } else {
            value = convertText(col, k < source.length ? source[k] : '');
          }
          snaps.add(_Snap(row, id));
          _setValue(row, id, value);
          if (x != null) _setBg(row, id, x[2]);
        }
      }
    });
    _say('$outH×$outW katak joylandi', undo: () => _restore(snaps, addedRows, addedCols));
  }

  // ---------- qator ----------
  Future<void> _addRows() async {
    var n = await pickMenu(context, 'Qator qo\'shish', {
      -1: 'Forma orqali kiritish', 1: '1', 5: '5', 10: '10', 50: '50', 100: '100', 0: 'Boshqa son…',
    });
    if (!mounted || n == null) return;
    if (n == -1) return _form(null);
    if (n == 0) {
      n = int.tryParse(await askText(context, 'Qator soni', '', keyboard: TextInputType.number) ?? '') ?? 0;
    }
    if (n < 1 || n > 5000) return;
    await _change(() {
      for (var k = 0; k < n!; k++) {
        rows.add(blankRow(t));
      }
    });
  }

  Future<void> _form(Map? row) async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => _RowForm(t, row ?? blankRow(t), isNew: row == null)),
    );
    if (result == null || !mounted) return;
    final data = jsonDecode(result) as Map<String, dynamic>;
    final action = data['action'];
    final values = data['v'] as Map<String, dynamic>;
    await _change(() {
      if (action == 'del') {
        rows.remove(row);
      } else if (action == 'ins') {
        rows.insert(rows.indexOf(row) + 1, <String, dynamic>{'id': newId(), 'v': <String, dynamic>{}});
      } else if (row == null) {
        rows.add(<String, dynamic>{'id': newId(), 'v': values});
      } else {
        row['v'] = values;
      }
    });
    if (action == 'more' && mounted) await _form(null);
  }

  List<String> _sums(List<_ViewRow> view, List shown) => _sumCache ??= [
        for (final c in shown)
          if (c['t'] == 'check')
            '${view.where((o) => jsTruthy(o.r['v']['${c['id']}'])).length}'
          else if (c['t'] == 'amount')
            fmtNum(view.fold<num>(0, (a, o) => a + (num.tryParse('${o.r['v']['${c['id']}']}') ?? 0)))
          else if (c['t'] == 'formula')
            fmtNum(view.fold<num>(0, (a, o) => a + (fxValue(t, o.r, c as Map) ?? 0)))
          else
            '',
      ];

  GridCell _cellAt(int ri, int ci, List<_ViewRow> view, List shown, List<String> sums) {
    if (ri < 0) return GridCell(text: ci < 0 ? '' : '${shown[ci]['n']}');
    if (ri == view.length) return GridCell(text: ci < 0 ? 'Σ' : sums[ci]);
    final o = view[ri];
    if (ci < 0) return GridCell(text: '${o.index + 1}');

    final c = shown[ci] as Map, r = o.r;
    final id = '${c['id']}';
    final v = r['v'][id];
    final st = c['st'] as Map?;
    final cellBg = hexColor(r['bg']?[id]);
    final bg = cellBg ?? hexColor(st?['bg']);
    final fg = cellBg != null ? textOn(cellBg) : (hexColor(st?['fg']) ?? (bg != null ? textOn(bg) : null));
    final align = switch (st?['a']) {
      'l' => TextAlign.left,
      'r' => TextAlign.right,
      'c' => TextAlign.center,
      _ => c['t'] == 'check' ? TextAlign.center : TextAlign.left,
    };
    var text = '';
    IconData? icon;
    String? url;
    if (c['t'] == 'check') {
      icon = jsTruthy(v) ? Icons.check_box : Icons.check_box_outline_blank;
    } else if (c['t'] == 'image') {
      if (v is String && v.isNotEmpty) url = v;
    } else if (c['t'] == 'formula') {
      text = _fxTexts[(ri, ci)] ??= fmtNum(fxValue(t, r, c));
    } else {
      text = v == null ? '' : (c['t'] == 'date' ? shortDate('$v') : '$v');
      // Juda uzun matn katakda baribir sig'maydi.
      if (text.length > 200) text = text.substring(0, 200);
    }
    return GridCell(
      text: text,
      icon: icon,
      imageKey: url,
      image: url == null ? null : _imageBytes(url),
      bg: bg,
      fg: fg,
      bold: jsTruthy(st?['b']),
      italic: jsTruthy(st?['i']),
      align: align,
      selected: _selected(ri, ci),
    );
  }

  void _onCellTap(int ri, int ci) {
    final view = _view(), shown = cols;
    final selecting = _from != null;
    if (ri < 0) {
      if (ci < 0) return;
      if (selecting) {
        if (view.isNotEmpty) _select(0, ci, view.length - 1, ci);
      } else {
        _colMenu(shown[ci] as Map);
      }
      return;
    }
    if (ri >= view.length) return;
    final r = view[ri].r;
    if (ci < 0) {
      if (!selecting) {
        _form(r);
      } else if (shown.isNotEmpty) {
        _select(ri, 0, ri, shown.length - 1);
      }
    } else if (selecting) {
      setState(() => _to = math.Point(ci, ri));
    } else {
      _tapCell(r, shown[ci] as Map);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = cols;
    final view = _view();
    final selecting = _from != null;
    final showSum = t['cfg']?['sum'] == true;
    final z = _zoom;
    final rowH = (t['cfg']?['rh'] == 'c' ? 34.0 : 46.0) * z;
    final theme = Theme.of(context);
    final sums = showSum ? _sums(view, shown) : const <String>[];
    final textStyle = theme.textTheme.bodyMedium ?? const TextStyle(fontSize: 14);

    final q = _rect;
    return PopScope(
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exitSelection();
      },
      child: Scaffold(
        appBar: selecting
            ? AppBar(
                leading: IconButton(tooltip: UiStr.sYopish, onPressed: _exitSelection, icon: const Icon(Icons.close)),
                title: Text('${(q!.width + 1) * (q.height + 1)} ta katak'),
                actions: [
                  IconButton(
                    tooltip: UiStr.sHammasiniTanlash,
                    onPressed: () => _select(0, 0, view.length - 1, shown.length - 1),
                    icon: const Icon(Icons.select_all),
                  ),
                ],
              )
            : AppBar(
                title: _searching
                    ? TextField(
                        autofocus: true,
                        decoration: const InputDecoration(hintText: UiStr.sQidirish),
                        onChanged: (v) {
                          _queryTimer?.cancel();
                          _queryTimer = Timer(const Duration(milliseconds: 250), () {
                            if (!mounted) return;
                            setState(() {
                              _query = v;
                              _from = _to = null;
                              _invalidate();
                            });
                          });
                        },
                      )
                    : Text('${t['n']}'),
                actions: [
                  IconButton(
                    onPressed: () => setState(() {
                      _queryTimer?.cancel();
                      _searching = !_searching;
                      _query = '';
                      _invalidate();
                    }),
                    tooltip: _searching ? UiStr.sYopish : UiStr.sQidirish,
                    icon: Icon(_searching ? Icons.close : Icons.search),
                  ),
                  IconButton(tooltip: UiStr.sQatorQoshish, onPressed: _addRows, icon: const Icon(Icons.add)),
                  IconButton(tooltip: UiStr.sMenyu, onPressed: _gridMenu, icon: const Icon(Icons.menu)),
                ],
              ),
        bottomNavigationBar: !selecting
            ? null
            : SafeArea(
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  TextButton(onPressed: _paste, child: const Text(UiStr.sJoylash)),
                  TextButton(
                    onPressed: () async {
                      final hex = await pickColor(context);
                      if (hex != null) _eachSelected((r, c) => _setBg(r, c, hex), 'Rang o\'zgardi');
                    },
                    child: const Text(UiStr.sRang),
                  ),
                  TextButton(
                    onPressed: () => _eachSelected((r, c) => (r['v'] as Map).remove(c), 'Tozalandi'),
                    child: const Text(UiStr.sOchirish2),
                  ),
                  TextButton(onPressed: _copy, child: const Text(UiStr.sNusxa)),
                ]),
              ),
        body: FastGrid(
          controller: _scroll,
          rowCount: view.length + (showSum ? 1 : 0),
          colWidths: [for (final c in shown) (((c['w'] as num?) ?? 1.6) * 56).roundToDouble() * z],
          rowHeight: rowH,
          labelWidth: 44.0 * z,
          fontSize: (textStyle.fontSize ?? 14) * z,
          padding: 4 * z,
          textStyle: textStyle,
          headColor: theme.scaffoldBackgroundColor,
          lineColor: theme.dividerColor,
          selectColor: theme.colorScheme.primary,
          cell: (r, c) => _cellAt(r, c, view, shown, sums),
          onTap: _onCellTap,
          onLongPress: (r, c) {
            if (r < 0 || r >= view.length || c < 0) return false;
            _select(r, c, r, c);
            return true;
          },
          onSelectDrag: (r, c) {
            if (_from == null || r >= view.length || (_to?.x == c && _to?.y == r)) return;
            setState(() => _to = math.Point(c, r));
          },
        ),
      ),
    );
  }
}
