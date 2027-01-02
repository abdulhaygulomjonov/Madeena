// Bir kutubxona ichidagi extension: protected a'zo chaqiruvi ataylab.
// ignore_for_file: invalid_use_of_protected_member
part of 'original_grid_screen.dart';

extension _GridEditing on _GridState {
  /// Tanlangan har bir katak uchun [edit], oxirida "Qaytarish".
  void _eachSelected(void Function(Map row, String col) edit, String done) {
    final q = _rect;
    if (q == null) return;
    final view = _view(), shown = cols;
    final snaps = <_Snap>[];
    _change(() {
      for (var r = q.top; r <= q.bottom && r < view.length; r++) {
        for (var c = q.left; c <= q.right && c < shown.length; c++) {
          final id = '${shown[c][K.id]}';
          snaps.add(_Snap(view[r].r, id));
          edit(view[r].r, id);
        }
      }
    });
    _say(done, undo: () => _restore(snaps, const [], const []));
  }

  void _restore(List<_Snap> snaps, List addedRows, List addedCols) => _change(() {
        final dropRows = Set<Object?>.identity()..addAll(addedRows);
        for (final o in snaps) {
          final v = o.row[K.v] as Map;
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
    final cells = <List<List<Object?>>>[];
    final lines = <String>[];
    for (var r = q.top; r <= q.bottom && r < view.length; r++) {
      final row = view[r].r;
      final copied = <List<Object?>>[];
      final texts = <String>[];
      for (var c = q.left; c <= q.right && c < shown.length; c++) {
        final col = shown[c] as Map;
        final id = '${col[K.id]}';
        final v = col[K.t] == 'formula' ? fxValue(t, row, col) : row[K.v][id];
        copied.add([v, col[K.t], (row[K.bg] as Map?)?[id]]);
        texts.add(col[K.t] == 'check'
            ? (jsTruthy(v) ? 'TRUE' : 'FALSE')
            : (col[K.t] == 'image' || v == null ? '' : quoteCell('$v', '\t')));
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
    final shown = List<Object?>.from(cols);
    final snaps = <_Snap>[];
    final addedRows = <Object?>[], addedCols = <Object?>[];
    await _change(() {
      while (view.length < q.top + outH) {
        final row = blankRow(t);
        rows.add(row);
        view.add(row);
        addedRows.add(row);
      }
      while (shown.length < q.left + outW) {
        final col = <String, Object?>{K.id: newId(), K.n: 'Ustun ${allCols.length + 1}', K.t: 'text', K.w: 1.6};
        allCols.add(col);
        shown.add(col);
        addedCols.add(col);
      }
      for (var i = 0; i < outH; i++) {
        final row = view[q.top + i];
        for (var j = 0; j < outW; j++) {
          final col = shown[q.left + j] as Map;
          if (col[K.t] == 'formula') continue;
          final k = j % w;
          final source = matrix[i % h];
          final x = rich != null && i % h < rich.length && k < rich[i % h].length ? rich[i % h][k] : null;
          final id = '${col[K.id]}';
          Object? value;
          if (x != null && x[1] == col[K.t]) {
            value = x[0];
          } else if (col[K.t] == 'image') {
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
    final data = jsonDecode(result) as Map<String, Object?>;
    final action = data[K.action];
    final values = data[K.v] as Map<String, Object?>;
    await _change(() {
      if (action == 'del') {
        rows.remove(row);
      } else if (action == 'ins') {
        rows.insert(rows.indexOf(row) + 1, <String, Object?>{K.id: newId(), K.v: <String, Object?>{}});
      } else if (row == null) {
        rows.add(<String, Object?>{K.id: newId(), K.v: values});
      } else {
        row[K.v] = values;
      }
    });
    if (action == 'more' && mounted) await _form(null);
  }

  List<String> _sums(List<_ViewRow> view, List shown) => _sumCache ??= [
        for (final c in shown)
          if (c[K.t] == 'check')
            '${view.where((o) => jsTruthy(o.r[K.v]['${c[K.id]}'])).length}'
          else if (c[K.t] == 'amount')
            fmtNum(view.fold<num>(0, (a, o) => a + (num.tryParse('${o.r[K.v]['${c[K.id]}']}') ?? 0)))
          else if (c[K.t] == 'formula')
            fmtNum(view.fold<num>(0, (a, o) => a + (fxValue(t, o.r, c as Map) ?? 0)))
          else
            '',
      ];

  GridCell _cellAt(int ri, int ci, List<_ViewRow> view, List shown, List<String> sums) {
    if (ri < 0) return GridCell(text: ci < 0 ? '' : '${shown[ci][K.n]}');
    if (ri == view.length) return GridCell(text: ci < 0 ? 'Σ' : sums[ci]);
    final o = view[ri];
    if (ci < 0) return GridCell(text: '${o.index + 1}');

    final c = shown[ci] as Map, r = o.r;
    final id = '${c[K.id]}';
    final v = r[K.v][id];
    final st = c[K.st] as Map?;
    final cellBg = hexColor(r[K.bg]?[id]);
    final bg = cellBg ?? hexColor(st?[K.bg]);
    final fg = cellBg != null ? textOn(cellBg) : (hexColor(st?[K.fg]) ?? (bg != null ? textOn(bg) : null));
    final align = switch (st?[K.a]) {
      'l' => TextAlign.left,
      'r' => TextAlign.right,
      'c' => TextAlign.center,
      _ => c[K.t] == 'check' ? TextAlign.center : TextAlign.left,
    };
    var text = '';
    IconData? icon;
    String? url;
    if (c[K.t] == 'check') {
      icon = jsTruthy(v) ? Icons.check_box : Icons.check_box_outline_blank;
    } else if (c[K.t] == 'image') {
      if (v is String && v.isNotEmpty) url = v;
    } else if (c[K.t] == 'formula') {
      text = _fxTexts[(ri, ci)] ??= fmtNum(fxValue(t, r, c));
    } else {
      text = v == null ? '' : (c[K.t] == 'date' ? shortDate('$v') : '$v');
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
      bold: jsTruthy(st?[K.b]),
      italic: jsTruthy(st?[K.i]),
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
}
