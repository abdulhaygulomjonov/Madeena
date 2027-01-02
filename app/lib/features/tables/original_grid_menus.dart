part of 'original_grid_screen.dart';

/// Ustun menyusi, formula, jadval menyusi va grafik.
extension _GridMenus on _GridState {
  // ---------- ustun ----------
  Map<String, Object?> _newCol() => {K.id: newId(), K.n: 'Ustun ${allCols.length + 1}', K.t: 'text', K.w: 1.6};

  Future<void> _editFormula(Map c) async {
    final s = await askText(context, 'Formula, masalan [1] + [2] * 2', '${c[K.fx] ?? ''}');
    if (s == null || !mounted) return;
    final refs = <String>[];
    try {
      fxParse(s, refs);
    } on FormatException catch (e) {
      return _say(e.message);
    }
    final unknown = refs.where((r) => colByName(t, r) == null).toList();
    if (unknown.isNotEmpty) return _say('Ustun topilmadi: ${unknown.join(', ')}');
    await _change(() => c[K.fx] = s);
  }

  Future<void> _colMenu(Map c) async {
    final id = '${c[K.id]}';
    final st = Map<String, Object?>.from((c[K.st] as Map?) ?? const {});
    void style(String k, Object? v) => _change(() {
          if (v == null || v == 0 || v == '') {
            st.remove(k);
          } else {
            st[k] = v;
          }
          if (st.isEmpty) {
            c.remove('st');
          } else {
            c[K.st] = st;
          }
        });

    final a = await pickMenu(context, '${c[K.n]}', {
      K.name: 'Nomini o\'zgartirish',
      K.type: 'Turi: ${colTypes[c[K.t]] ?? c[K.t]}',
      K.width: 'Kengligi: ${c[K.w] ?? 1.6}',
      if (c[K.t] == 'select') K.opts: 'Variantlar',
      if (c[K.t] == 'formula') K.fx: 'Formula: ${c[K.fx] ?? ''}',
      K.b: 'Qalin',
      K.i: 'Qiyshiq',
      K.a: 'Tekislash',
      K.bg: 'Fon rangi',
      K.fg: 'Matn rangi',
      K.sg: jsTruthy(c[K.sg]) ? 'Grafikda xulosa: yoqilgan' : 'Grafikda xulosa: o\'chiq',
      K.left: '◀ Chapga surish',
      K.right: '▶ O\'ngga surish',
      K.insert: 'Chap tomonga ustun qo\'shish',
      K.asc: 'Saralash: A → Z',
      K.desc: 'Saralash: Z → A',
      K.nosort: 'Saralashni olib tashlash',
      K.filter: 'Shu ustun bo\'yicha filtr',
      K.nofilter: 'Filtrni o\'chirish',
      if (c[K.t] == 'check') K.all: 'Ko\'rinayotgan qatorlarni belgilash',
      if (c[K.t] == 'check') K.none: 'Ko\'rinayotgan belgilarni olib tashlash',
      K.hide: 'Yashirish',
      K.del: 'Ustunni o\'chirish',
    });
    if (!mounted || a == null) return;
    final i = allCols.indexOf(c);
    switch (a) {
      case 'name':
        final s = await askText(context, 'Ustun nomi', '${c[K.n]}');
        if (s != null && s.trim().isNotEmpty) await _change(() => c[K.n] = s.trim());
      case 'type':
        final k = await pickMenu(context, 'Ustun turi', colTypes);
        if (k == null) return;
        await _change(() => c[K.t] = k);
        if (k == 'formula' && mounted) await _editFormula(c);
      case 'fx':
        await _editFormula(c);
      case 'width':
        final s = await askText(context, 'Kengligi (0.3 - 4)', '${c[K.w] ?? 1.6}',
            keyboard: const TextInputType.numberWithOptions(decimal: true));
        final w = double.tryParse((s ?? '').replaceAll(',', '.'));
        if (w != null) await _change(() => c[K.w] = w.clamp(0.3, 4.0));
      case 'opts':
        final s = await askText(context, 'Har qatorga bitta variant', ((c[K.opts] as List?) ?? const []).join('\n'));
        if (s != null) {
          await _change(() => c[K.opts] = s.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList());
        }
      case 'b':
      case 'i':
        style(a, jsTruthy(st[a]) ? 0 : 1);
      case 'a':
        style('a', const {K.l: 'c', K.c: 'r', K.r: 'l'}[st[K.a]] ?? 'l');
      case 'bg':
      case 'fg':
        final hex = await pickColor(context);
        if (hex != null) style(a, hex);
      case 'sg':
        await _change(() => jsTruthy(c[K.sg]) ? c.remove('sg') : c[K.sg] = 1);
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
        await _change(() => t[K.s] = {K.c: c[K.id], K.asc: a == 'asc'});
      case 'nosort':
        await _change(() => t[K.s] = null);
      case 'filter':
        final value = c[K.t] == 'check'
            ? await pickMenu(context, 'Ko\'rsatish', {'1': 'Faqat belgilanganlar', '0': 'Faqat belgilanmaganlar'})
            : await askText(context, 'Qiymat o\'z ichiga olsin', '');
        if (value != null) await _change(() => t[K.f] = value.isEmpty ? null : {K.c: c[K.id], K.v: value});
      case 'nofilter':
        await _change(() => t[K.f] = null);
      case 'all':
      case 'none':
        final view = _view();
        await _change(() {
          for (final o in view) {
            _setValue(o.r, id, a == 'all' ? 1 : null);
          }
        });
      case 'hide':
        await _change(() => c[K.vis] = false);
      case 'del':
        if (await confirmDelete(context, '"${c[K.n]}" ustuni va undagi ma\'lumot o\'chirilsinmi?')) {
          await _change(() {
            allCols.remove(c);
            for (final r in rows) {
              (r[K.v] as Map).remove(id);
              _setBg(r as Map, id, null);
            }
            if ((t[K.s] as Map?)?[K.c] == c[K.id]) t[K.s] = null;
            if ((t[K.f] as Map?)?[K.c] == c[K.id]) t[K.f] = null;
          });
        }
    }
  }

  // ---------- jadval menyusi ----------
  Future<void> _gridMenu() async {
    final hidden = allCols.length - cols.length;
    final cfg = t[K.cfg] as Map?;
    final compact = cfg?[K.rh] == 'c';
    final showSum = cfg?[K.sum] == true;
    final a = await pickMenu(context, '${t[K.n]}', {
      K.col: 'Ustun qo\'shish',
      K.select: 'Katak tanlash · nusxa olish / joylash',
      K.rh: compact ? 'Qator balandligi: Zich (oddiyga o\'tish)' : 'Qator balandligi: Oddiy (zichga o\'tish)',
      K.sum: showSum ? 'Jami qatori (Σ): Yoqilgan' : 'Jami qatori (Σ): O\'chiq',
      K.graph: 'Grafik · ustunlar xulosasi',
      K.zoom: 'Masshtab: ${(_zoom * 100).round()}%',
      K.csv: 'CSV sifatida ulashish',
      if (hidden > 0) K.show: 'Yashirin ustunlarni ko\'rsatish ($hidden)',
      K.clear: 'Filtr va saralashni tozalash',
      K.unchk: 'Hamma belgilarni olib tashlash',
    });
    if (!mounted || a == null) return;
    switch (a) {
      case 'col':
        await _change(() => allCols.add(_newCol()));
      case 'select':
        if (_view().isNotEmpty && cols.isNotEmpty) _select(0, 0, 0, 0);
      case 'rh':
        await _change(() {
          final cfg = (t[K.cfg] ??= <String, Object?>{}) as Map;
          cfg[K.rh] = cfg[K.rh] == 'c' ? 'n' : 'c';
        });
      case 'sum':
        await _change(() {
          final cfg = (t[K.cfg] ??= <String, Object?>{}) as Map;
          cfg[K.sum] = !(cfg[K.sum] == true);
        });
      case 'graph':
        _graph();
      case 'zoom':
        final z = await pickMenu(context, 'Masshtab', {
          for (final x in const [0.3, 0.4, 0.5, 0.6, 0.8, 1.0, 1.2, 1.5]) x: '${(x * 100).round()}%',
        });
        if (z != null) await _change(() => t[K.gz] = z);
      case 'csv':
        final safe = '${t[K.n]}'.replaceAll(RegExp(r'[^\w\-]+'), '_');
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
        await _change(() => t[K.f] = t[K.s] = null);
      case 'unchk':
        if (!await confirmDelete(context, 'Barcha belgilar o\'chirilsinmi?')) return;
        await _change(() {
          for (final r in rows) {
            for (final c in allCols) {
              if (c[K.t] == 'check') (r[K.v] as Map).remove('${c[K.id]}');
            }
          }
        });
    }
  }

  void _graph() {
    final chosen = allCols.where((c) => jsTruthy(c[K.sg])).toList();
    final n = rows.length;
    final parts = math.max(1, math.min(30, n));
    final size = math.max(1, (n / parts).ceil());
    final color = Theme.of(context).colorScheme.primary;
    final blocks = <Widget>[];
    for (final c in chosen) {
      final id = '${c[K.id]}';
      final sums = List<double>.filled(parts, 0);
      for (var i = 0; i < n; i++) {
        final r = rows[i] as Map;
        final v = r[K.v][id];
        final b = math.min(parts - 1, i ~/ size);
        if (c[K.t] == 'formula') {
          sums[b] += fxValue(t, r, c as Map) ?? 0;
        } else if (c[K.t] == 'amount') {
          sums[b] += double.tryParse('${v ?? ''}') ?? 0;
        } else if (v != null && v != '' && v != 0) {
          sums[b] += 1;
        }
      }
      final top = sums.fold<double>(1e-9, math.max);
      blocks.addAll([
        const SizedBox(height: 16),
        Text('${c[K.n]} · Jami: ${fmtNum(sums.fold<double>(0, (a, b) => a + b))}'),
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
}
