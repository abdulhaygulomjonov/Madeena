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
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';
import '../../core/storage/original_import.dart';
import 'original_common.dart';
import 'original_text.dart';

/// Rasm: asl ilovadagidek 240 px, JPEG 72, data URL.
Future<String?> _pickImage() async {
  final file = await openFile(acceptedTypeGroups: const [XTypeGroup(label: 'Rasm', mimeTypes: ['image/*'])]);
  if (file == null) return null;
  var im = img.decodeImage(await file.readAsBytes());
  if (im == null) return null;
  im = img.bakeOrientation(im);
  final s = math.min(1.0, 240 / math.max(im.width, im.height));
  final small = img.copyResize(im,
      width: math.max(1, (im.width * s).round()), height: math.max(1, (im.height * s).round()));
  return 'data:image/jpeg;base64,${base64Encode(img.encodeJpg(small, quality: 72))}';
}

final _images = <String, Uint8List?>{};
Widget _image(String url) {
  final bytes = _images.putIfAbsent(url, () {
    try {
      return base64Decode(url.substring(url.indexOf(',') + 1));
    } on FormatException {
      return null;
    }
  });
  return bytes == null ? const Icon(Icons.broken_image_outlined) : Image.memory(bytes, gaplessPlayback: true);
}

class _ViewRow {
  final Map r;
  final int index;
  _ViewRow(this.r, this.index);
}

class _Snap {
  final Map row;
  final String col;
  final bool hadValue, hadBg;
  final dynamic value, bg;
  _Snap(this.row, this.col)
      : hadValue = (row['v'] as Map).containsKey(col),
        value = row['v'][col],
        hadBg = (row['bg'] as Map?)?.containsKey(col) ?? false,
        bg = (row['bg'] as Map?)?[col];
}

class _Clip {
  final String tsv;
  /// Har katak: [qiymat, ustun turi, rang]
  final List<List<List<dynamic>>> cells;
  _Clip(this.tsv, this.cells);
}

_Clip? _clip;

void _setBg(Map row, String col, dynamic hex) {
  final bg = Map<String, dynamic>.from((row['bg'] as Map?) ?? const {});
  if (hex == null || hex == '') {
    bg.remove(col);
  } else {
    bg[col] = hex;
  }
  if (bg.isEmpty) {
    row.remove('bg');
  } else {
    row['bg'] = bg;
  }
}

void _setValue(Map row, String col, dynamic v) {
  final values = row['v'] as Map;
  if (v == null || v == '') {
    values.remove(col);
  } else {
    values[col] = v;
  }
}

class OriginalGridScreen extends StatefulWidget {
  final Map<String, dynamic> env;
  final Map<String, dynamic> table;
  final VoidCallback? onSaved;
  const OriginalGridScreen(this.env, this.table, {this.onSaved, super.key});
  @override
  State<OriginalGridScreen> createState() => _GridState();
}

class _GridState extends State<OriginalGridScreen> {
  Map<String, dynamic> get t => widget.table;
  List get allCols => t['cols'] as List;
  List get rows => t['rows'] as List;
  List get cols => allCols.where((c) => c['vis'] != false).toList();

  /// Tanlov: ko'rinayotgan qator/ustun indekslari.
  math.Point<int>? _from, _to;
  bool _dragSelecting = false;
  final _gridKey = GlobalKey();
  final _vCtrl = ScrollController();
  final _hCtrl = ScrollController();
  String _query = '';
  bool _searching = false;

  Timer? _posTimer;
  String get _posKey => 'grid-pos-${t['id'] ?? t['n']}';

  @override
  void initState() {
    super.initState();
    _vCtrl.addListener(_posDebounced);
    _restorePos();
  }

  void _posDebounced() {
    _posTimer?.cancel();
    _posTimer = Timer(const Duration(milliseconds: 400), _savePos);
  }

  Future<void> _savePos() async {
    if (!_vCtrl.hasClients) return;
    final y = _vCtrl.offset;
    final x = _hCtrl.hasClients ? _hCtrl.offset : null;
    final key = _posKey;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setDouble('$key-y', y);
      if (x != null) await sp.setDouble('$key-x', x);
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
    if (y == null) return;
    final ty = y, tx = x;
    for (final delay in const [0, 150, 500]) {
      Future.delayed(Duration(milliseconds: delay), () {
        if (!mounted || !_vCtrl.hasClients) return;
        final pos = _vCtrl.position;
        if (!pos.hasContentDimensions) return;
        _vCtrl.jumpTo(ty.clamp(pos.minScrollExtent, pos.maxScrollExtent));
        if (tx != null && _hCtrl.hasClients && _hCtrl.position.hasContentDimensions) {
          _hCtrl.jumpTo(tx.clamp(_hCtrl.position.minScrollExtent, _hCtrl.position.maxScrollExtent));
        }
      });
    }
  }

  @override
  void dispose() {
    _posTimer?.cancel();
    _savePos();
    _vCtrl.removeListener(_posDebounced);
    _vCtrl.dispose();
    _hCtrl.dispose();
    super.dispose();
  }
  /// Har jadvalning o'z masshtabi; tanlanmagan bo'lsa avvalgi umumiy qiymat.
  double get _zoom => ((t['gz'] ?? widget.env['gz']) as num?)?.toDouble() ?? 1;

  Future<void> _change(VoidCallback edit) async {
    if (!mounted) return;
    setState(edit);
    t['m'] = DateTime.now().millisecondsSinceEpoch;
    await persist(context, widget.env);
    widget.onSaved?.call();
  }

  void _say(String text, {VoidCallback? undo}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        duration: Duration(seconds: undo == null ? 2 : 6),
        action: undo == null ? null : SnackBarAction(label: 'Qaytarish', onPressed: undo),
      ));
  }

  Map? _col(dynamic id) {
    for (final c in allCols) {
      if (c['id'] == id) return c as Map;
    }
    return null;
  }

  /// visRows: filtr, qidiruv, saralash.
  List<_ViewRow> _view() {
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
      out.sort((a, b) {
        final u = '${a.r['v']['${sc['id']}'] ?? ''}', w = '${b.r['v']['${sc['id']}'] ?? ''}';
        final nu = num.tryParse(u), nw = num.tryParse(w);
        final res = sc['t'] == 'amount' || sc['t'] == 'check'
            ? (nu ?? 0).compareTo(nw ?? 0)
            : (nu != null && nw != null ? nu.compareTo(nw) : u.compareTo(w));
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
        for (final o in snaps) {
          final v = o.row['v'] as Map;
          if (o.hadValue) {
            v[o.col] = o.value;
          } else {
            v.remove(o.col);
          }
          _setBg(o.row, o.col, o.hadBg ? o.bg : null);
        }
        rows.removeWhere(addedRows.contains);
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

  // ---------- ustun ----------
  Map<String, dynamic> _newCol() => {'id': newId(), 'n': 'Ustun ${allCols.length + 1}', 't': 'text', 'w': 1.6};

  Future<void> _editFormula(Map c) async {
    final s = await askText(context, 'Formula, masalan [1] + [2] * 2', '${c['fx'] ?? ''}');
    if (s == null || !mounted) return;
    final refs = <String>[];
    try {
      fxParse(s, refs);
    } on FormatException catch (e) {
      return _say(e.message);
    }
    final unknown = refs.where((r) => colByName(t, r) == null).toList();
    if (unknown.isNotEmpty) return _say('Ustun topilmadi: ${unknown.join(', ')}');
    await _change(() => c['fx'] = s);
  }

  Future<void> _colMenu(Map c) async {
    final id = '${c['id']}';
    final st = Map<String, dynamic>.from((c['st'] as Map?) ?? const {});
    void style(String k, dynamic v) => _change(() {
          if (v == null || v == 0 || v == '') {
            st.remove(k);
          } else {
            st[k] = v;
          }
          if (st.isEmpty) {
            c.remove('st');
          } else {
            c['st'] = st;
          }
        });

    final a = await pickMenu(context, '${c['n']}', {
      'name': 'Nomini o\'zgartirish',
      'type': 'Turi: ${colTypes[c['t']] ?? c['t']}',
      'width': 'Kengligi: ${c['w']}',
      if (c['t'] == 'select') 'opts': 'Variantlar',
      if (c['t'] == 'formula') 'fx': 'Formula: ${c['fx'] ?? ''}',
      'b': 'Qalin',
      'i': 'Qiyshiq',
      'a': 'Tekislash',
      'bg': 'Fon rangi',
      'fg': 'Matn rangi',
      'sg': jsTruthy(c['sg']) ? 'Grafikda xulosa: yoqilgan' : 'Grafikda xulosa: o\'chiq',
      'left': '◀ Chapga surish',
      'right': '▶ O\'ngga surish',
      'insert': 'Chap tomonga ustun qo\'shish',
      'asc': 'Saralash: A → Z',
      'desc': 'Saralash: Z → A',
      'nosort': 'Saralashni olib tashlash',
      'filter': 'Shu ustun bo\'yicha filtr',
      'nofilter': 'Filtrni o\'chirish',
      if (c['t'] == 'check') 'all': 'Ko\'rinayotgan qatorlarni belgilash',
      if (c['t'] == 'check') 'none': 'Ko\'rinayotgan belgilarni olib tashlash',
      'hide': 'Yashirish',
      'del': 'Ustunni o\'chirish',
    });
    if (!mounted || a == null) return;
    final i = allCols.indexOf(c);
    switch (a) {
      case 'name':
        final s = await askText(context, 'Ustun nomi', '${c['n']}');
        if (s != null && s.trim().isNotEmpty) await _change(() => c['n'] = s.trim());
      case 'type':
        final k = await pickMenu(context, 'Ustun turi', colTypes);
        if (k == null) return;
        await _change(() => c['t'] = k);
        if (k == 'formula' && mounted) await _editFormula(c);
      case 'fx':
        await _editFormula(c);
      case 'width':
        final s = await askText(context, 'Kengligi (0.3 - 4)', '${c['w']}',
            keyboard: const TextInputType.numberWithOptions(decimal: true));
        final w = double.tryParse((s ?? '').replaceAll(',', '.'));
        if (w != null) await _change(() => c['w'] = w.clamp(0.3, 4.0));
      case 'opts':
        final s = await askText(context, 'Har qatorga bitta variant', ((c['opts'] as List?) ?? const []).join('\n'));
        if (s != null) {
          await _change(() => c['opts'] = s.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList());
        }
      case 'b':
      case 'i':
        style(a, jsTruthy(st[a]) ? 0 : 1);
      case 'a':
        style('a', const {'l': 'c', 'c': 'r', 'r': 'l'}[st['a']] ?? 'l');
      case 'bg':
      case 'fg':
        final hex = await pickColor(context);
        if (hex != null) style(a, hex);
      case 'sg':
        await _change(() => jsTruthy(c['sg']) ? c.remove('sg') : c['sg'] = 1);
      case 'left':
      case 'right':
        final j = a == 'left' ? i - 1 : i + 1;
        if (j >= 0 && j < allCols.length) {
          await _change(() {
            allCols[i] = allCols[j];
            allCols[j] = c;
          });
        }
      case 'insert':
        await _change(() => allCols.insert(i, _newCol()));
      case 'asc':
      case 'desc':
        await _change(() => t['s'] = {'c': c['id'], 'asc': a == 'asc'});
      case 'nosort':
        await _change(() => t['s'] = null);
      case 'filter':
        final value = c['t'] == 'check'
            ? await pickMenu(context, 'Ko\'rsatish', {'1': 'Faqat belgilanganlar', '0': 'Faqat belgilanmaganlar'})
            : await askText(context, 'Qiymat o\'z ichiga olsin', '');
        if (value != null) await _change(() => t['f'] = value.isEmpty ? null : {'c': c['id'], 'v': value});
      case 'nofilter':
        await _change(() => t['f'] = null);
      case 'all':
      case 'none':
        final view = _view();
        await _change(() {
          for (final o in view) {
            _setValue(o.r, id, a == 'all' ? 1 : null);
          }
        });
      case 'hide':
        await _change(() => c['vis'] = false);
      case 'del':
        if (await confirmDelete(context, '"${c['n']}" ustuni va undagi ma\'lumot o\'chirilsinmi?')) {
          await _change(() {
            allCols.remove(c);
            for (final r in rows) {
              (r['v'] as Map).remove(id);
              _setBg(r as Map, id, null);
            }
            if (t['s']?['c'] == c['id']) t['s'] = null;
            if (t['f']?['c'] == c['id']) t['f'] = null;
          });
        }
    }
  }

  // ---------- jadval menyusi ----------
  Future<void> _gridMenu() async {
    final hidden = allCols.length - cols.length;
    final compact = t['cfg']?['rh'] == 'c';
    final showSum = t['cfg']?['sum'] == true;
    final a = await pickMenu(context, '${t['n']}', {
      'col': 'Ustun qo\'shish',
      'select': 'Katak tanlash · nusxa olish / joylash',
      'rh': compact ? 'Qator balandligi: Zich (oddiyga o\'tish)' : 'Qator balandligi: Oddiy (zichga o\'tish)',
      'sum': showSum ? 'Jami qatori (Σ): Yoqilgan' : 'Jami qatori (Σ): O\'chiq',
      'graph': 'Grafik · ustunlar xulosasi',
      'zoom': 'Masshtab: ${(_zoom * 100).round()}%',
      'csv': 'CSV sifatida ulashish',
      if (hidden > 0) 'show': 'Yashirin ustunlarni ko\'rsatish ($hidden)',
      'clear': 'Filtr va saralashni tozalash',
      'unchk': 'Hamma belgilarni olib tashlash',
    });
    if (!mounted || a == null) return;
    switch (a) {
      case 'col':
        await _change(() => allCols.add(_newCol()));
      case 'select':
        if (_view().isNotEmpty && cols.isNotEmpty) _select(0, 0, 0, 0);
      case 'rh':
        await _change(() {
          final cfg = (t['cfg'] ??= <String, dynamic>{}) as Map;
          cfg['rh'] = cfg['rh'] == 'c' ? 'n' : 'c';
        });
      case 'sum':
        await _change(() {
          final cfg = (t['cfg'] ??= <String, dynamic>{}) as Map;
          cfg['sum'] = !(cfg['sum'] == true);
        });
      case 'graph':
        _graph();
      case 'zoom':
        final z = await pickMenu(context, 'Masshtab', {
          for (final x in const [0.3, 0.4, 0.5, 0.6, 0.8, 1.0, 1.2, 1.5]) x: '${(x * 100).round()}%',
        });
        if (z != null) await _change(() => t['gz'] = z);
      case 'csv':
        final safe = '${t['n']}'.replaceAll(RegExp(r'[^\w\-]+'), '_');
        final file = File('${(await getTemporaryDirectory()).path}/${safe.isEmpty ? 'jadval' : safe}.csv');
        await file.writeAsString('﻿${tableCsv(t)}');
        await Share.shareXFiles([XFile(file.path, mimeType: 'text/csv')]);
      case 'show':
        await _change(() {
          for (final c in allCols) {
            (c as Map).remove('vis');
          }
        });
      case 'clear':
        await _change(() => t['f'] = t['s'] = null);
      case 'unchk':
        if (!await confirmDelete(context, 'Barcha belgilar o\'chirilsinmi?')) return;
        await _change(() {
          for (final r in rows) {
            for (final c in allCols) {
              if (c['t'] == 'check') (r['v'] as Map).remove('${c['id']}');
            }
          }
        });
    }
  }

  void _graph() {
    final chosen = allCols.where((c) => jsTruthy(c['sg'])).toList();
    final n = rows.length;
    final parts = math.max(1, math.min(30, n));
    final size = math.max(1, (n / parts).ceil());
    final color = Theme.of(context).colorScheme.primary;
    final blocks = <Widget>[];
    for (final c in chosen) {
      final id = '${c['id']}';
      final sums = List<double>.filled(parts, 0);
      for (var i = 0; i < n; i++) {
        final r = rows[i] as Map;
        final v = r['v'][id];
        final b = math.min(parts - 1, i ~/ size);
        if (c['t'] == 'formula') {
          sums[b] += fxValue(t, r, c as Map) ?? 0;
        } else if (c['t'] == 'amount') {
          sums[b] += double.tryParse('${v ?? ''}') ?? 0;
        } else if (v != null && v != '' && v != 0) {
          sums[b] += 1;
        }
      }
      final top = sums.fold<double>(1e-9, math.max);
      blocks.addAll([
        const SizedBox(height: 16),
        Text('${c['n']} · Jami: ${fmtNum(sums.fold<double>(0, (a, b) => a + b))}'),
        SizedBox(
          height: 100,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final s in sums)
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  height: math.max(2.0, s / top * 100),
                  color: color,
                ),
              ),
          ]),
        ),
      ]);
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(16), children: [
          Text(chosen.isEmpty ? 'Ustun menyusida "Grafikda xulosa" ni yoqing.' : 'Grafik · har bo\'lakda ~$size qator'),
          ...blocks,
        ]),
      ),
    );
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
    final head = theme.scaffoldBackgroundColor;
    final sums = [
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

    TableViewCell box(Widget child,
            {Color? bg, Alignment align = Alignment.center, VoidCallback? tap, VoidCallback? hold, bool sel = false}) =>
        TableViewCell(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: tap,
            onLongPress: hold,
            child: Container(
              alignment: align,
              padding: EdgeInsets.symmetric(horizontal: 4 * z),
              decoration: BoxDecoration(
                color: bg,
                border: Border.all(color: sel ? theme.colorScheme.primary : theme.dividerColor, width: sel ? 2.5 : 0.5),
              ),
              child: child,
            ),
          ),
        );
    Text txt(String s, {TextStyle? style}) => Text(s,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textScaler: TextScaler.linear(z),
        style: style);

    final q = _rect;
    return PopScope(
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exitSelection();
      },
      child: Scaffold(
        appBar: selecting
            ? AppBar(
                leading: IconButton(onPressed: _exitSelection, icon: const Icon(Icons.close)),
                title: Text('${(q!.width + 1) * (q.height + 1)} ta katak'),
                actions: [
                  IconButton(
                    tooltip: 'Hammasini tanlash',
                    onPressed: () => _select(0, 0, view.length - 1, shown.length - 1),
                    icon: const Icon(Icons.select_all),
                  ),
                ],
              )
            : AppBar(
                title: _searching
                    ? TextField(
                        autofocus: true,
                        decoration: const InputDecoration(hintText: 'Qidirish'),
                        onChanged: (v) => setState(() => _query = v),
                      )
                    : Text('${t['n']}'),
                actions: [
                  IconButton(
                    onPressed: () => setState(() {
                      _searching = !_searching;
                      _query = '';
                    }),
                    icon: Icon(_searching ? Icons.close : Icons.search),
                  ),
                  IconButton(tooltip: 'Qator qo\'shish', onPressed: _addRows, icon: const Icon(Icons.add)),
                  IconButton(tooltip: 'Menyu', onPressed: _gridMenu, icon: const Icon(Icons.menu)),
                ],
              ),
        bottomNavigationBar: !selecting
            ? null
            : SafeArea(
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  TextButton(onPressed: _paste, child: const Text('Joylash')),
                  TextButton(
                    onPressed: () async {
                      final hex = await pickColor(context);
                      if (hex != null) _eachSelected((r, c) => _setBg(r, c, hex), 'Rang o\'zgardi');
                    },
                    child: const Text('Rang'),
                  ),
                  TextButton(
                    onPressed: () => _eachSelected((r, c) => (r['v'] as Map).remove(c), 'Tozalandi'),
                    child: const Text('O\'chirish'),
                  ),
                  TextButton(onPressed: _copy, child: const Text('Nusxa')),
                ]),
              ),
        body: Listener(
          onPointerMove: (ev) {
            if (!_dragSelecting) return;
            final box = _gridKey.currentContext?.findRenderObject() as RenderBox?;
            if (box == null) return;
            final local = box.globalToLocal(ev.position);
            final vx = (_hCtrl.hasClients ? _hCtrl.offset : 0.0) + local.dx;
            final vy = (_vCtrl.hasClients ? _vCtrl.offset : 0.0) + local.dy;
            final ri = ((vy - rowH) / rowH).floor();
            if (ri < 0 || ri >= view.length) return;
            double x = 44.0 * z;
            int foundCi = -1;
            for (var i = 0; i < shown.length; i++) {
              final w = ((shown[i]['w'] as num) * 56).roundToDouble() * z;
              if (vx >= x && vx < x + w) {
                foundCi = i;
                break;
              }
              x += w;
            }
            if (foundCi >= 0 && (_to?.x != foundCi || _to?.y != ri)) {
              setState(() => _to = math.Point(foundCi, ri));
            }
          },
          onPointerUp: (_) {
            if (_dragSelecting) _dragSelecting = false;
          },
          onPointerCancel: (_) {
            if (_dragSelecting) _dragSelecting = false;
          },
          child: TableView.builder(
            key: _gridKey,
            verticalDetails: ScrollableDetails.vertical(controller: _vCtrl),
            horizontalDetails: ScrollableDetails.horizontal(controller: _hCtrl),
            diagonalDragBehavior: DiagonalDragBehavior.free,
          pinnedRowCount: 1,
          pinnedColumnCount: 1,
          columnCount: shown.length + 1,
          rowCount: view.length + 1 + (showSum ? 1 : 0),
          columnBuilder: (i) => TableSpan(
            extent: FixedTableSpanExtent(
                (i == 0 ? 44.0 : ((shown[i - 1]['w'] as num) * 56).roundToDouble()) * z),
          ),
          rowBuilder: (i) => TableSpan(extent: FixedTableSpanExtent(rowH)),
          cellBuilder: (context, at) {
            final ci = at.column - 1, ri = at.row - 1;
            if (ri < 0) {
              if (ci < 0) return box(txt(''), bg: head);
              return box(txt('${shown[ci]['n']}'), bg: head, tap: () {
                if (selecting) {
                  _select(0, ci, view.length - 1, ci);
                } else {
                  _colMenu(shown[ci] as Map);
                }
              });
            }
            if (ri == view.length) return box(txt(ci < 0 ? 'Σ' : sums[ci]));
            final o = view[ri];
            if (ci < 0) {
              return box(txt('${o.index + 1}'), bg: head, tap: () {
                if (selecting) {
                  _select(ri, 0, ri, shown.length - 1);
                } else {
                  _form(o.r);
                }
              });
            }

            final c = shown[ci] as Map, r = o.r;
            final id = '${c['id']}';
            final v = r['v'][id];
            final st = (c['st'] as Map?) ?? const {};
            final cellBg = hexColor(r['bg']?[id]);
            final bg = cellBg ?? hexColor(st['bg']);
            final fg = cellBg != null ? textOn(cellBg) : (hexColor(st['fg']) ?? (bg != null ? textOn(bg) : null));
            final align = switch (st['a']) {
              'l' => Alignment.centerLeft,
              'r' => Alignment.centerRight,
              'c' => Alignment.center,
              _ => c['t'] == 'check' ? Alignment.center : Alignment.centerLeft,
            };
            final style = TextStyle(
              color: fg,
              fontWeight: jsTruthy(st['b']) ? FontWeight.w700 : null,
              fontStyle: jsTruthy(st['i']) ? FontStyle.italic : null,
            );
            final Widget child;
            if (c['t'] == 'check') {
              child = Icon(jsTruthy(v) ? Icons.check_box : Icons.check_box_outline_blank, size: 20 * z, color: fg);
            } else if (c['t'] == 'image') {
              child = v is String && v.isNotEmpty ? _image(v) : const SizedBox();
            } else if (c['t'] == 'formula') {
              child = txt(fmtNum(fxValue(t, r, c)), style: style);
            } else {
              child = txt(v == null ? '' : (c['t'] == 'date' ? shortDate('$v') : '$v'), style: style);
            }
            return box(
              child,
              bg: bg,
              align: align,
              sel: _selected(ri, ci),
              tap: () {
                if (selecting) {
                  setState(() => _to = math.Point(ci, ri));
                } else {
                  _tapCell(r, c);
                }
              },
              hold: () {
                HapticFeedback.mediumImpact();
                _dragSelecting = true;
                _select(ri, ci, ri, ci);
              },
            );
          },
        ),
        ),
      ),
    );
  }
}

/// Qator formasi. Natija JSON matn: {action: save|more|del|ins, v: {...}}.
class _RowForm extends StatefulWidget {
  final Map table, row;
  final bool isNew;
  const _RowForm(this.table, this.row, {required this.isNew});
  @override
  State<_RowForm> createState() => _RowFormState();
}

class _RowFormState extends State<_RowForm> {
  late final Map<String, dynamic> v = Map<String, dynamic>.from(widget.row['v'] as Map);

  void _done(String action) => Navigator.of(context).pop(jsonEncode({'action': action, 'v': v}));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.isNew ? 'Yangi qator' : 'Qator'), actions: [
        TextButton(onPressed: () => _done('save'), child: const Text('Saqlash')),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        for (final c in widget.table['cols'] as List)
          if (c['t'] != 'formula') _field(c as Map),
        if (widget.isNew)
          OutlinedButton(onPressed: () => _done('more'), child: const Text('Saqlash va yana qo\'shish'))
        else ...[
          OutlinedButton(onPressed: () => _done('ins'), child: const Text('Pastiga bo\'sh qator qo\'shish')),
          TextButton(
            onPressed: () async {
              if (await confirmDelete(context, 'Qator o\'chirilsinmi?') && mounted) _done('del');
            },
            child: const Text('Qatorni o\'chirish'),
          ),
        ],
      ]),
    );
  }

  Widget _field(Map c) {
    final id = '${c['id']}';
    void put(dynamic x) => setState(() {
          if (x == null || x == '') {
            v.remove(id);
          } else {
            v[id] = x;
          }
        });
    switch (c['t']) {
      case 'check':
        return CheckboxListTile(
          title: Text('${c['n']}'),
          value: jsTruthy(v[id]),
          onChanged: (on) => put(on == true ? 1 : null),
        );
      case 'date':
        return ListTile(
          title: Text('${c['n']}'),
          subtitle: Text(shortDate('${v[id] ?? ''}')),
          trailing: IconButton(onPressed: () => put(null), icon: const Icon(Icons.clear)),
          onTap: () async {
            final d = await showDatePicker(
              context: context,
              initialDate: DateTime.tryParse('${v[id]}') ?? DateTime.now(),
              firstDate: DateTime(1900),
              lastDate: DateTime(2200),
            );
            if (d != null && mounted) put(isoDate(d));
          },
        );
      case 'image':
        return ListTile(
          title: Text('${c['n']}'),
          leading: v[id] is String ? SizedBox(width: 56, child: _image(v[id] as String)) : null,
          trailing: IconButton(onPressed: () => put(null), icon: const Icon(Icons.clear)),
          onTap: () async {
            final url = await _pickImage();
            if (url != null && mounted) put(url);
          },
        );
      default:
        final amount = c['t'] == 'amount';
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextFormField(
            initialValue: '${v[id] ?? ''}',
            decoration: InputDecoration(labelText: '${c['n']}'),
            keyboardType: amount ? const TextInputType.numberWithOptions(decimal: true, signed: true) : null,
            onChanged: (s) {
              final x = amount ? num.tryParse(s.replaceAll(',', '.')) : s;
              if (x == null || x == '') {
                v.remove(id);
              } else {
                v[id] = x;
              }
            },
          ),
        );
    }
  }
}
