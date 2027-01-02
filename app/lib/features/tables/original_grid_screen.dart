import '../../core/models/keys.dart';
import 'package:flutter/foundation.dart' show compute;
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
import '../../core/utils/perf.dart';
import 'fast_grid.dart';
import 'original_common.dart';
import 'original_text.dart';
import '../../app/l10n/strings_ui.dart';

part 'original_grid_helpers.dart';
part 'original_grid_menus.dart';
part 'original_grid_row_form.dart';
part 'original_grid_edit.dart';

class OriginalGridScreen extends StatefulWidget {
  final Map<String, Object?> env;
  final Map<String, Object?> table;
  final VoidCallback? onSaved;
  const OriginalGridScreen(this.env, this.table, {this.onSaved, super.key});
  @override
  State<OriginalGridScreen> createState() => _GridState();
}

class _GridState extends State<OriginalGridScreen> with WidgetsBindingObserver {
  Map<String, Object?> get t => widget.table;
  List get allCols => t[K.cols] as List;
  List get rows => t[K.rows] as List;
  List get cols => _colsCache ??= allCols.where((c) => c[K.vis] != false).toList();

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
  String get _posKey => 'grid-pos-${t[K.id] ?? t[K.n]}';

  @override
  void initState() {
    super.initState();
    // Jadval ichi ro'yxatdan alohida "ekran" bo'lib o'lchanadi.
    Perf.push('jadval-ichi');
    final opened = Stopwatch()..start();
    WidgetsBinding.instance.addPostFrameCallback((_) => Perf.sample('jadval.ochilish', opened.elapsedMicroseconds));
    // Faqat sonlar: jadval nomi va matni hisobotga yozilmaydi.
    int count(String type) => allCols.where((c) => c[K.t] == type).length;
    Perf.note('jadval-tuzilishi',
        '${rows.length} qator, ${allCols.length} ustun (formula ${count('formula')}, rasm ${count('image')}, '
        'belgi ${count('check')}), yigindi ${(t[K.cfg] as Map?)?[K.sum] == true}, '
        'saralash ${t[K.s] != null}, filtr ${t[K.f] != null}');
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
        final v = (rows[i] as Map)[K.v];
        if (v is Map && v.length > 1) last = i;
      }
      if (last > 3) {
        final z = _zoom;
        final rowH = ((t[K.cfg] as Map?)?[K.rh] == 'c' ? 34.0 : 46.0) * z;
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
    Perf.pop();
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
    widget.env[K.u] = now;
    final data = widget.env[K.data];
    if (data is Map) data[K.u] = now;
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
  double get _zoom => ((t[K.gz] ?? widget.env[K.gz]) as num?)?.toDouble() ?? 1;

  Future<void> _change(VoidCallback edit) async {
    if (!mounted) return;
    setState(() {
      edit();
      _invalidate();
    });
    t[K.m] = DateTime.now().millisecondsSinceEpoch;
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

  Map? _col(Object? id) {
    for (final c in allCols) {
      if (c[K.id] == id) return c as Map;
    }
    return null;
  }

  /// visRows: filtr, qidiruv, saralash.
  List<_ViewRow> _view() => _viewCache ??= Perf.time<List<_ViewRow>>('jadval.korinish', _buildView);

  List<_ViewRow> _buildView() {
    var out = [for (var i = 0; i < rows.length; i++) _ViewRow(rows[i] as Map, i)];
    final f = t[K.f] as Map?;
    final fc = f == null ? null : _col(f[K.c]);
    if (fc != null) {
      out = out.where((o) {
        final v = o.r[K.v]['${fc[K.id]}'];
        if (fc[K.t] == 'check') return '${f![K.v]}' == '1' ? jsTruthy(v) : !jsTruthy(v);
        return '${v ?? ''}'.toLowerCase().contains('${f![K.v]}'.toLowerCase());
      }).toList();
    }
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      out = out
          .where((o) => allCols.any((c) =>
              c[K.t] != 'check' && c[K.t] != 'image' && '${o.r[K.v]['${c[K.id]}'] ?? ''}'.toLowerCase().contains(q)))
          .toList();
    }
    final s = t[K.s] as Map?;
    final sc = s == null ? null : _col(s[K.c]);
    if (sc != null) {
      final dir = s![K.asc] == true ? 1 : -1;
      // Saralash kaliti har qator uchun bir marta hisoblanadi.
      final keys = <int, (String, num?)>{};
      for (final o in out) {
        final u = '${sc[K.t] == 'formula' ? fxValue(t, o.r, sc) ?? '' : o.r[K.v]['${sc[K.id]}'] ?? ''}';
        keys[o.index] = (u, num.tryParse(u));
      }
      final numeric = sc[K.t] == 'amount' || sc[K.t] == 'check';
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
    final id = '${c[K.id]}';
    final v = r[K.v][id];
    void put(Object? x) => _change(() => _setValue(r, id, x));
    switch (c[K.t]) {
      case 'formula':
        _say('Formula ustuni avtomatik hisoblanadi');
      case 'check':
        put(jsTruthy(v) ? null : 1);
      case 'image':
        final a = await pickMenu(context, '${c[K.n]}', {1: 'Rasm tanlash', 0: 'Tozalash'});
        if (a == 0) put(null);
        if (a == 1) {
          final url = await _pickImage();
          if (url != null) put(url);
        }
      case 'date':
        final a = await pickMenu(context, '${c[K.n]}', {1: 'Sana tanlash', 0: 'Tozalash'});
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
        final opts = (c[K.opts] as List?) ?? const [];
        final i = await pickMenu(context, '${c[K.n]}', {
          for (var k = 0; k < opts.length; k++) k: '${opts[k]}',
          -1: 'Boshqa qiymat…',
          -2: 'Tozalash',
        });
        if (!mounted || i == null) return;
        if (i >= 0) return put(opts[i]);
        if (i == -2) return put(null);
        final other = await askText(context, '${c[K.n]}', '${v ?? ''}');
        if (other != null) put(other);
      default:
        final amount = c[K.t] == 'amount';
        final s = await askText(context, '${c[K.n]}', '${v ?? ''}',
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

  @override
  Widget build(BuildContext context) {
    final shown = cols;
    final view = _view();
    final selecting = _from != null;
    final cfg = t[K.cfg] as Map?;
    final showSum = cfg?[K.sum] == true;
    final z = _zoom;
    final rowH = (cfg?[K.rh] == 'c' ? 34.0 : 46.0) * z;
    final theme = Theme.of(context);
    final sums = showSum ? Perf.time('jadval.yigindi', () => _sums(view, shown)) : const <String>[];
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
                    : Text('${t[K.n]}'),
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
                    onPressed: () => _eachSelected((r, c) => (r[K.v] as Map).remove(c), 'Tozalandi'),
                    child: const Text(UiStr.sOchirish2),
                  ),
                  TextButton(onPressed: _copy, child: const Text(UiStr.sNusxa)),
                ]),
              ),
        body: FastGrid(
          controller: _scroll,
          rowCount: view.length + (showSum ? 1 : 0),
          colWidths: [for (final c in shown) (((c[K.w] as num?) ?? 1.6) * 56).roundToDouble() * z],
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
