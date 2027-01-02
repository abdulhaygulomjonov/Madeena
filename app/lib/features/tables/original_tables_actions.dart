// Bir kutubxona ichidagi extension: protected a'zo chaqiruvi ataylab.
// ignore_for_file: invalid_use_of_protected_member
part of 'original_tables_screen.dart';

extension _TablesActions on _OriginalTablesScreenState {
  Future<void> _info(String title, String body) => showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(child: SelectableText(body)),
        ),
      );

  Future<void> _pickBackup() async {
    try {
      final file = await openFile();
      if (file == null) return;
      final stats = await importBackup(await file.readAsBytes());
      await ref.read(unifiedStoreProvider).reloadFromDisk();
      await _load();
      if (mounted) await _info('Import bajarildi', stats.text());
    } catch (e, st) {
      AppLog.error(e, st, 'tables_import');
      if (mounted) await _info('Import bo\'lmadi', userError(e));
    }
  }

  Future<void> _importCsv() async {
    try {
      final file = await openFile();
      if (file == null) return;
      final name = file.name.replaceAll(RegExp(r'\.[^.]*$'), '');
      final table = tableFromCsv(
        name.isEmpty ? 'Import' : name,
        utf8.decode(await file.readAsBytes()),
        [if (_tag != null) _tag],
      );
      _change(() => _tables.add(table));
    } catch (e, st) {
      AppLog.error(e, st, 'tables_csv');
      if (mounted) await _info('CSV o\'qilmadi', userError(e));
    }
  }

  Future<void> _open(Map table) async {
    final store = ref.read(unifiedStoreProvider);
    store.editing++;
    try {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => OriginalGridScreen(
            _env!,
            table as Map<String, Object?>,
            onSaved: () => ref.read(unifiedStoreProvider).saveEdited(_env!),
          ),
        ),
      );
    } finally {
      store.editing--;
    }
    if (mounted) setState(() {});
  }

  Future<void> _newTable() async {
    final kind = await pickMenu(context, 'Yangi jadval', {K.empty: 'Bo\'sh jadval', K.daily: 'Kunlik (30 kun)'});
    if (kind == null || !mounted) return;
    final name = await askText(context, 'Jadval nomi', '');
    if (name == null) return;
    final cols = <Map<String, Object?>>[];
    final rows = <Map<String, Object?>>[];
    if (kind == 'daily') {
      cols.add({K.id: newId(), K.n: 'SANA', K.t: 'date', K.w: 1.7});
      cols.add({K.id: newId(), K.n: 'No', K.t: 'amount', K.w: 1.1});
      for (var i = 1; i <= 10; i++) {
        cols.add({K.id: newId(), K.n: '$i', K.t: 'check', K.w: 1});
      }
      final now = DateTime.now();
      for (var i = 0; i < 30; i++) {
        rows.add({
          K.id: newId(),
          K.v: <String, Object?>{'${cols[0][K.id]}': isoDate(DateTime(now.year, now.month, now.day + i))},
        });
      }
    } else {
      cols.add({K.id: newId(), K.n: 'Ustun 1', K.t: 'text', K.w: 1.6});
      for (var i = 0; i < 5; i++) {
        rows.add({K.id: newId(), K.v: <String, Object?>{}});
      }
    }
    final table = <String, Object?>{
      K.id: newId(),
      K.n: name.trim().isEmpty ? 'Jadval' : name.trim(),
      K.tags: <Object?>[if (_tag != null) _tag],
      K.cols: cols,
      K.rows: rows,
      K.m: DateTime.now().millisecondsSinceEpoch,
      K.cfg: {K.sum: true, K.rh: 'n'},
      K.f: null,
      K.s: null,
    };
    _change(() => _tables.add(table));
    await _open(table);
  }

  /// `stwAdd` / `stwMk` (block-01.js) bilan 1:1
  Future<void> _addToStats(Map t) async {
    final cols = (t[K.cols] as List?) ?? const [];
    final checks = <Map>[];
    final amounts = <Map>[];
    final texts = <Map>[];
    for (final raw in cols) {
      final c = raw as Map;
      if (c[K.t] == 'check') {
        checks.add(c);
      } else if (c[K.t] == 'amount') {
        amounts.add(c);
      } else if (c[K.t] == 'text') {
        texts.add(c);
      }
    }

    final opts = <String, String>{};
    if (checks.isNotEmpty) {
      opts['check:-1'] = 'Belgilar bajarilishi (doira)';
    }
    for (final c in amounts) {
      opts['sum:${c[K.id]}'] = 'Summa grafigi: ${c[K.n]}';
    }
    for (final c in texts) {
      opts['cat:${c[K.id]}'] = 'Qiymatlar soni: ${c[K.n]}';
    }
    if (opts.isEmpty) {
      await _info('Statistikaga qo\'shish', 'Bu jadvalda vizualizatsiya uchun belgi (check), summa yoki matn ustuni yo\'q.');
      return;
    }

    final picked = await pickMenu(context, 'Statistikaga qo\'shish — ${t[K.n]}', opts);
    if (picked == null || !mounted) return;
    final parts = picked.split(':');
    final kind = parts[0];
    final cid = int.tryParse(parts[1]) ?? 0;
    final data = _env![K.data] as Map;
    final stw = (data[K.stw] ??= <Object?>[]) as List;
    final exists = stw.any((w) => w[K.tid] == t[K.id] && w[K.k] == kind && (w[K.c] ?? 0) == cid);
    if (!exists) {
      _change(() {
        stw.add({
          K.id: newId(),
          K.tid: t[K.id],
          K.k: kind,
          K.c: cid < 0 ? 0 : cid,
          K.p: kind == 'check' ? 'week' : 'month',
          K.o: 0,
        });
      });
    }
    if (!mounted) return;
    final openStats = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(exists ? 'Bu allaqachon Statistikada bor' : 'Statistikaga qo\'shildi'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text(UiStr.sYopish)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text(UiStr.sStatistikaniOchish)),
        ],
      ),
    );
    if (openStats == true && mounted) {
      ref.read(navProvider.notifier).showTab(MainTab.stats);
    }
  }

  Future<void> _tableMenu(Map t) async {
    final a = await pickMenu(context, '${t[K.n]}', {
      K.open: 'Ochish',
      K.stats: 'Statistikaga qo\'shish (vizualizatsiya)',
      K.name: 'Nomini o\'zgartirish',
      K.tags: 'Teglar',
      K.dup: 'Nusxa olish',
      K.del: 'O\'chirish',
    });
    if (a == null || !mounted) return;
    void touch() => t[K.m] = DateTime.now().millisecondsSinceEpoch;
    switch (a) {
      case 'open':
        await _open(t);
      case 'stats':
        await _addToStats(t);
      case 'name':
        final n = await askText(context, 'Jadval nomi', '${t[K.n]}');
        if (n != null && n.trim().isNotEmpty) {
          _change(() {
            t[K.n] = n.trim();
            touch();
          });
        }
      case 'tags':
        final chosen = List<Object?>.from((t[K.tags] as List?) ?? const []);
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => StatefulBuilder(
            builder: (ctx, redraw) => AlertDialog(
              title: const Text(UiStr.sTeglar),
              content: _tags.isEmpty
                  ? const Text(UiStr.sTegYoqAvvalYarating)
                  : Wrap(spacing: 8, children: [
                      for (final g in _tags)
                        FilterChip(
                          label: Text('${g[K.n]}'),
                          selected: chosen.contains(g[K.id]),
                          onSelected: (on) => redraw(() => on ? chosen.add(g[K.id]) : chosen.remove(g[K.id])),
                        ),
                    ]),
              actions: [FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text(UiStr.sSaqlash))],
            ),
          ),
        );
        if (ok == true) {
          _change(() {
            t[K.tags] = chosen;
            touch();
          });
        }
      case 'dup':
        // Katta jadvalni nusxalash UI oqimini to'xtatmasligi uchun alohida oqimda bajariladi.
        final copy = await compute(_cloneJson, t);
        if (!mounted) return;
        copy[K.id] = newId();
        copy[K.n] = '${t[K.n]} (nusxa)';
        copy[K.m] = DateTime.now().millisecondsSinceEpoch;
        _change(() => _tables.add(copy));
      case 'del':
        if (await confirmDelete(context, '"${t[K.n]}" jadvali o\'chirilsinmi?')) {
          await trashTable(ref.read(prefsStoreProvider), t);
          if (!mounted) return;
          _change(() => _tables.remove(t));
        }
    }
  }

  Future<void> _manageTags() async {
    final i = await pickMenu(context, 'Teg bo\'yicha filtr', {
      -1: 'Hamma jadvallar',
      for (var k = 0; k < _tags.length; k++) k: '${_tags[k][K.n]}',
      -2: 'Yangi teg yaratish',
      if (_tag != null) -3: 'Tanlangan tegni tahrirlash',
      if (_tag != null) -4: 'Tanlangan tegni o\'chirish',
    });
    if (i == null || !mounted) return;
    if (i >= 0) return setState(() => _tag = _tags[i][K.id]);
    if (i == -1) return setState(() => _tag = null);
    final old = i == -2 ? null : _tags.firstWhere((g) => g[K.id] == _tag) as Map;
    if (i == -4) {
      if (await confirmDelete(context, '"${old![K.n]}" tegi o\'chirilsinmi?')) {
        _change(() {
          _tags.remove(old);
          for (final t in _tables) {
            (t[K.tags] as List?)?.remove(old[K.id]);
          }
          _tag = null;
        });
      }
      return;
    }
    final name = await askText(context, 'Teg nomi', old == null ? '' : '${old[K.n]}');
    if (name == null || name.trim().isEmpty || !mounted) return;
    final color = await pickColor(context, tagColors);
    if (color == null) return;
    final c = color.isEmpty ? (old?[K.c] ?? tagColors[6]) : color;
    _change(() {
      if (old == null) {
        _tags.add(<String, Object?>{K.id: newId(), K.n: name.trim(), K.c: c});
      } else {
        old[K.n] = name.trim();
        old[K.c] = c;
      }
    });
  }

  Future<void> _sortMenu() async {
    final a = await pickMenu(context, 'Saralash', {
      K.name: '${_sort == 'name' ? '✓ ' : ''}Nomi bo\'yicha',
      K.newKey: '${_sort == 'new' ? '✓ ' : ''}Yaratilgan vaqti',
      K.mod: '${_sort == 'mod' ? '✓ ' : ''}O\'zgartirilgan vaqti',
      K.dir: _asc ? 'Tartib: o\'sish ▲ (almashtirish)' : 'Tartib: kamayish ▼ (almashtirish)',
    });
    if (a == null || !mounted) return;
    final store = ref.read(unifiedStoreProvider);
    setState(() {
      if (a == 'dir') {
        _asc = !_asc;
        store.setLs('tb-asc', _asc ? '1' : '0');
      } else {
        _sort = a;
        store.setLs('tb-sort', _sort);
      }
    });
  }
}
