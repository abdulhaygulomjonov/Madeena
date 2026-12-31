part of 'original_grid_screen.dart';

/// Ustun menyusi, formula, jadval menyusi va grafik.
extension _GridMenus on _GridState {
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
      'width': 'Kengligi: ${c['w'] ?? 1.6}',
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
        final s = await askText(context, 'Kengligi (0.3 - 4)', '${c['w'] ?? 1.6}',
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
}
