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
            table as Map<String, dynamic>,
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
    final kind = await pickMenu(context, 'Yangi jadval', {'empty': 'Bo\'sh jadval', 'daily': 'Kunlik (30 kun)'});
    if (kind == null || !mounted) return;
    final name = await askText(context, 'Jadval nomi', '');
    if (name == null) return;
    final cols = <Map<String, dynamic>>[];
    final rows = <Map<String, dynamic>>[];
    if (kind == 'daily') {
      cols.add({'id': newId(), 'n': 'SANA', 't': 'date', 'w': 1.7});
      cols.add({'id': newId(), 'n': 'No', 't': 'amount', 'w': 1.1});
      for (var i = 1; i <= 10; i++) {
        cols.add({'id': newId(), 'n': '$i', 't': 'check', 'w': 1});
      }
      final now = DateTime.now();
      for (var i = 0; i < 30; i++) {
        rows.add({
          'id': newId(),
          'v': <String, dynamic>{'${cols[0]['id']}': isoDate(DateTime(now.year, now.month, now.day + i))},
        });
      }
    } else {
      cols.add({'id': newId(), 'n': 'Ustun 1', 't': 'text', 'w': 1.6});
      for (var i = 0; i < 5; i++) {
        rows.add({'id': newId(), 'v': <String, dynamic>{}});
      }
    }
    final table = <String, dynamic>{
      'id': newId(),
      'n': name.trim().isEmpty ? 'Jadval' : name.trim(),
      'tags': <dynamic>[if (_tag != null) _tag],
      'cols': cols,
      'rows': rows,
      'm': DateTime.now().millisecondsSinceEpoch,
      'cfg': {'sum': true, 'rh': 'n'},
      'f': null,
      's': null,
    };
    _change(() => _tables.add(table));
    await _open(table);
  }

  /// `stwAdd` / `stwMk` (block-01.js) bilan 1:1
  Future<void> _addToStats(Map t) async {
    final cols = (t['cols'] as List?) ?? const [];
    final checks = <Map>[];
    final amounts = <Map>[];
    final texts = <Map>[];
    for (final raw in cols) {
      final c = raw as Map;
      if (c['t'] == 'check') {
        checks.add(c);
      } else if (c['t'] == 'amount') {
        amounts.add(c);
      } else if (c['t'] == 'text') {
        texts.add(c);
      }
    }

    final opts = <String, String>{};
    if (checks.isNotEmpty) {
      opts['check:-1'] = 'Belgilar bajarilishi (doira)';
    }
    for (final c in amounts) {
      opts['sum:${c['id']}'] = 'Summa grafigi: ${c['n']}';
    }
    for (final c in texts) {
      opts['cat:${c['id']}'] = 'Qiymatlar soni: ${c['n']}';
    }
    if (opts.isEmpty) {
      await _info('Statistikaga qo\'shish', 'Bu jadvalda vizualizatsiya uchun belgi (check), summa yoki matn ustuni yo\'q.');
      return;
    }

    final picked = await pickMenu(context, 'Statistikaga qo\'shish — ${t['n']}', opts);
    if (picked == null || !mounted) return;
    final parts = picked.split(':');
    final kind = parts[0];
    final cid = int.tryParse(parts[1]) ?? 0;
    final stw = (_env!['data']['stw'] ??= <dynamic>[]) as List;
    final exists = stw.any((w) => w['tid'] == t['id'] && w['k'] == kind && (w['c'] ?? 0) == cid);
    if (!exists) {
      _change(() {
        stw.add({
          'id': newId(),
          'tid': t['id'],
          'k': kind,
          'c': cid < 0 ? 0 : cid,
          'p': kind == 'check' ? 'week' : 'month',
          'o': 0,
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
    final a = await pickMenu(context, '${t['n']}', {
      'open': 'Ochish',
      'stats': 'Statistikaga qo\'shish (vizualizatsiya)',
      'name': 'Nomini o\'zgartirish',
      'tags': 'Teglar',
      'dup': 'Nusxa olish',
      'del': 'O\'chirish',
    });
    if (a == null || !mounted) return;
    void touch() => t['m'] = DateTime.now().millisecondsSinceEpoch;
    switch (a) {
      case 'open':
        await _open(t);
      case 'stats':
        await _addToStats(t);
      case 'name':
        final n = await askText(context, 'Jadval nomi', '${t['n']}');
        if (n != null && n.trim().isNotEmpty) {
          _change(() {
            t['n'] = n.trim();
            touch();
          });
        }
      case 'tags':
        final chosen = List<dynamic>.from((t['tags'] as List?) ?? const []);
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
                          label: Text('${g['n']}'),
                          selected: chosen.contains(g['id']),
                          onSelected: (on) => redraw(() => on ? chosen.add(g['id']) : chosen.remove(g['id'])),
                        ),
                    ]),
              actions: [FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text(UiStr.sSaqlash))],
            ),
          ),
        );
        if (ok == true) {
          _change(() {
            t['tags'] = chosen;
            touch();
          });
        }
      case 'dup':
        // Katta jadvalni nusxalash UI oqimini to'xtatmasligi uchun alohida oqimda bajariladi.
        final copy = await compute(_cloneJson, t);
        if (!mounted) return;
        copy['id'] = newId();
        copy['n'] = '${t['n']} (nusxa)';
        copy['m'] = DateTime.now().millisecondsSinceEpoch;
        _change(() => _tables.add(copy));
      case 'del':
        if (await confirmDelete(context, '"${t['n']}" jadvali o\'chirilsinmi?')) {
          _change(() => _tables.remove(t));
        }
    }
  }

  Future<void> _manageTags() async {
    final i = await pickMenu(context, 'Teg bo\'yicha filtr', {
      -1: 'Hamma jadvallar',
      for (var k = 0; k < _tags.length; k++) k: '${_tags[k]['n']}',
      -2: 'Yangi teg yaratish',
      if (_tag != null) -3: 'Tanlangan tegni tahrirlash',
      if (_tag != null) -4: 'Tanlangan tegni o\'chirish',
    });
    if (i == null || !mounted) return;
    if (i >= 0) return setState(() => _tag = _tags[i]['id']);
    if (i == -1) return setState(() => _tag = null);
    final old = i == -2 ? null : _tags.firstWhere((g) => g['id'] == _tag) as Map;
    if (i == -4) {
      if (await confirmDelete(context, '"${old!['n']}" tegi o\'chirilsinmi?')) {
        _change(() {
          _tags.remove(old);
          for (final t in _tables) {
            (t['tags'] as List?)?.remove(old['id']);
          }
          _tag = null;
        });
      }
      return;
    }
    final name = await askText(context, 'Teg nomi', old == null ? '' : '${old['n']}');
    if (name == null || name.trim().isEmpty || !mounted) return;
    final color = await pickColor(context, tagColors);
    if (color == null) return;
    final c = color.isEmpty ? (old?['c'] ?? tagColors[6]) : color;
    _change(() {
      if (old == null) {
        _tags.add(<String, dynamic>{'id': newId(), 'n': name.trim(), 'c': c});
      } else {
        old['n'] = name.trim();
        old['c'] = c;
      }
    });
  }

  Future<void> _sortMenu() async {
    final a = await pickMenu(context, 'Saralash', {
      'name': '${_sort == 'name' ? '✓ ' : ''}Nomi bo\'yicha',
      'new': '${_sort == 'new' ? '✓ ' : ''}Yaratilgan vaqti',
      'mod': '${_sort == 'mod' ? '✓ ' : ''}O\'zgartirilgan vaqti',
      'dir': _asc ? 'Tartib: o\'sish ▲ (almashtirish)' : 'Tartib: kamayish ▼ (almashtirish)',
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
