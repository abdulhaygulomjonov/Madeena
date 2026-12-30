import 'dart:convert';

import 'sync_data_probe.dart';
import 'sync_models.dart';

/// Yozuv va maydon darajasida ziddiyatlarni hal qilish (deterministic CRDT/LWW merge).
///
/// Muhim qoidalar:
/// 1. Qurilma soatiga ishonilmaydi: server `updatedAt` (yoki mavjud bo'lmaganda `opId`) ishlatiladi.
/// 2. O'chirilgan yozuv (`deletedAt != null`) boshqa qurilmadan qaytib kelmaydi (tombstone ustunligi).
/// 3. Sanagichlar (`zikr`, `yulduz`, `fokus`) delta + `appliedOps` to'plami bilan birlashtiriladi:
///    ikkala qurilmada offline qo'shilgan sonlar yo'qolmaydi va qayta yuborishda ikki marta qo'shilmaydi.
class SyncMerge {
  SyncMerge._();

  /// Ikkita `SyncRecord` ni server vaqti va tombstone qoidalari bo'yicha birlashtiradi.
  static SyncRecord mergeRecord(SyncRecord local, SyncRecord remote) {
    // Sanagich yozuvlari uchun delta/CRDT qo'shish (yo'qolmasin, ikki marta qo'shilmasin).
    if (local.collection == 'counters' || remote.collection == 'counters') {
      return _mergeCounterRecord(local, remote);
    }

    final localDeleted = local.deletedAtMs;
    final remoteDeleted = remote.deletedAtMs;

    // Ikkalasi ham o'chirilgan -> eng kechroq o'chirilgani qoladi.
    if (localDeleted != null && remoteDeleted != null) {
      return _compareOrder(local, remote) >= 0 ? local : remote;
    }

    // Tombstone ustunligi: agar bir tomonda o'chirilgan bo'lsa va narigi tomon
    // undan yangiroq server vaqti bilan qayta yaratilmagan bo'lsa, o'chirilgan holat saqlanadi.
    if (remoteDeleted != null && _compareVersion(local.serverUpdatedAtMs, remoteDeleted) <= 0) {
      return remote;
    }
    if (localDeleted != null && _compareVersion(remote.serverUpdatedAtMs, localDeleted) <= 0) {
      return local;
    }

    return _compareOrder(local, remote) >= 0 ? local : remote;
  }

  /// Idempotent delta-sanagich birlashtiruvi (`zikr`, `stars`, `focus`).
  static SyncRecord _mergeCounterRecord(SyncRecord local, SyncRecord remote) {
    final baseL = _asInt(local.payload['base']);
    final baseR = _asInt(remote.payload['base']);
    final base = baseL >= baseR ? baseL : baseR;

    final ops = <String, int>{};
    void absorb(Object? raw) {
      if (raw is! Map) return;
      for (final e in raw.entries) {
        final k = e.key.toString();
        final v = _asInt(e.value);
        if (k.isNotEmpty && v != 0) ops[k] = v;
      }
    }

    absorb(local.payload['ops']);
    absorb(remote.payload['ops']);

    final total = base + ops.values.fold<int>(0, (s, v) => s + v);
    final winner = _compareOrder(local, remote) >= 0 ? local : remote;
    return winner.copyWith(
      payload: <String, dynamic>{
        'base': base,
        'ops': ops,
        'total': total < 0 ? 0 : total,
      },
      deletedAtMs: null,
    );
  }

  static int _compareVersion(int a, int b) => a.compareTo(b);

  static int _compareOrder(SyncRecord a, SyncRecord b) {
    // 1. Server vaqti ustun (qurilma soatiga ishonmaymiz).
    if (a.serverUpdatedAtMs != b.serverUpdatedAtMs) {
      return a.serverUpdatedAtMs.compareTo(b.serverUpdatedAtMs);
    }
    // 2. Bir xil server vaqtida (yoki ikkalasi hali offline) deterministic opId bo'yicha.
    final opCmp = a.lastOpId.compareTo(b.lastOpId);
    if (opCmp != 0) return opCmp;
    return a.deviceId.compareTo(b.deviceId);
  }

  /// Birinchi bog'lashda yoki ziddiyatda ikkita to'liq snapshotni birlashtiradi.
  /// Hech qaysi yozuv yo'qolmaydi: ID bo'yicha birlashtirish, ro'yxatlar uchun dedup,
  /// sanagichlar (`zk-total`, `nd-shop.bonus`) uchun xavfsiz birlashtirish.
  static Map<String, dynamic> mergeEnvelopes(
    Map<String, dynamic> localPack,
    Map<String, dynamic> remotePack,
  ) {
    final lData = _cloneMap(localPack['data']);
    final rData = _cloneMap(remotePack['data']);
    // Ro'yxatda yo'q kalitlar ham saqlansin; bir xil kalitda telefondagi ustun.
    final mergedData = <String, dynamic>{...rData, ...lData};

    // 1. ID bo'yicha birlashtiriladigan ro'yxatlar.
    for (final key in ['tasks', 'dates', 'daily', 'blocks', 'acts', 'lib', 'ttags', 'stw']) {
      mergedData[key] = _mergeListById(lData[key], rData[key]);
    }

    // 2. Jadvallar (`tb.tables` va `tb.tags`).
    final lTb = _cloneMap(lData['tb']);
    final rTb = _cloneMap(rData['tb']);
    mergedData['tb'] = <String, dynamic>{
      'tags': _mergeListById(lTb['tags'], rTb['tags']),
      'tables': _mergeTables(lTb['tables'], rTb['tables']),
      'open': lTb['open'] ?? rTb['open'] ?? 0,
    };

    // 3. `cats`, `log`, `bdone`, `sn`.
    mergedData['cats'] = _mergeListById(lData['cats'], rData['cats']);
    mergedData['log'] = _mergeMapShallow(lData['log'], rData['log']);
    mergedData['bdone'] = _mergeMapShallow(lData['bdone'], rData['bdone']);
    final lSn = _cloneMap(lData['sn']);
    final rSn = _cloneMap(rData['sn']);
    mergedData['sn'] = <String, dynamic>{
      'i': _mergeListById(lSn['i'], rSn['i']),
      'd': _mergeMapShallow(lSn['d'], rSn['d']),
      'fz': _asInt(lSn['fz']) > _asInt(rSn['fz']) ? _asInt(lSn['fz']) : _asInt(rSn['fz']),
    };

    // 4. `zk` sanagichi (ikkalasidan eng kattasi yoki birlashtirilgan itemlar).
    mergedData['zk'] = _mergeZkMap(lData['zk'], rData['zk']);

    final now = DateTime.now().millisecondsSinceEpoch;
    final lu = _asInt(localPack['u']);
    final ru = _asInt(remotePack['u']);
    final u = [lu, ru, now].reduce((a, b) => a > b ? a : b);

    // 5. `ls` va `x.prefs`.
    final mergedLs = _mergePrefsMaps(
      _cloneMap(localPack['ls']),
      _cloneMap(remotePack['ls']),
    );
    final lX = _cloneMap(localPack['x']);
    final rX = _cloneMap(remotePack['x']);
    final mergedXPrefs = _mergePrefsMaps(
      _cloneMap(lX['prefs']),
      _cloneMap(rX['prefs']),
    );

    final mergedAvatar = (lX['avatar'] is Map &&
            ((lX['avatar'] as Map)['b64']?.toString() ?? '').isNotEmpty)
        ? lX['avatar']
        : rX['avatar'];

    final mergedNative = _mergeMapShallow(lX['native'], rX['native']);

    return <String, dynamic>{
      'app': 'sanalar-va-vazifalar',
      'v': 3,
      'u': u,
      'data': mergedData,
      'ls': mergedLs,
      'x': <String, dynamic>{
        'prefs': mergedXPrefs,
        'avatar': mergedAvatar,
        'native': mergedNative,
      },
    };
  }

  static List<dynamic> _mergeTables(Object? localRaw, Object? remoteRaw) {
    final lList = localRaw is List ? localRaw : const [];
    final rList = remoteRaw is List ? remoteRaw : const [];
    final byId = <String, Map<String, dynamic>>{};
    final order = <String>[];

    void putTable(Object? item, {required bool preferNewRows}) {
      if (item is! Map) return;
      final copy = _cloneMap(item);
      final id = (copy['id'] ?? copy['n'] ?? '').toString();
      if (id.isEmpty) return;
      if (!byId.containsKey(id)) {
        byId[id] = copy;
        order.add(id);
        return;
      }
      final existing = byId[id]!;
      final mergedRows = _mergeListById(
        preferNewRows ? existing['rows'] : copy['rows'],
        preferNewRows ? copy['rows'] : existing['rows'],
      );
      existing['rows'] = mergedRows;
      if (preferNewRows) {
        if ((copy['cols'] as List?)?.length != null &&
            ((copy['cols'] as List?)?.length ?? 0) >=
                ((existing['cols'] as List?)?.length ?? 0)) {
          existing['cols'] = copy['cols'];
        }
      }
    }

    for (final t in rList) {
      putTable(t, preferNewRows: false);
    }
    for (final t in lList) {
      putTable(t, preferNewRows: true);
    }
    return [for (final id in order) byId[id]!];
  }

  static List<dynamic> _mergeListById(Object? localRaw, Object? remoteRaw) {
    final lList = localRaw is List ? localRaw : const [];
    final rList = remoteRaw is List ? remoteRaw : const [];
    final byKey = <String, dynamic>{};
    final order = <String>[];

    void add(Object? item) {
      final k = _itemKey(item);
      if (!byKey.containsKey(k)) {
        order.add(k);
        byKey[k] = item is Map ? _cloneMap(item) : item;
      } else if (item is Map) {
        // Tombstone bo'lsa o'chirilgan holat ustun.
        final prev = byKey[k];
        if (prev is Map && prev['deletedAt'] != null && item['deletedAt'] == null) {
          return;
        }
        final prevU = prev is Map ? _asInt(prev['u']) : 0;
        final nextU = _asInt(item['u']);
        if (item['deletedAt'] != null || nextU >= prevU) {
          byKey[k] = _cloneMap(item);
        }
      }
    }

    for (final e in rList) {
      add(e);
    }
    for (final e in lList) {
      add(e);
    }
    return [for (final k in order) byKey[k]];
  }

  static Map<String, dynamic> _mergeMapShallow(Object? localRaw, Object? remoteRaw) {
    final out = _cloneMap(remoteRaw);
    final l = _cloneMap(localRaw);
    for (final e in l.entries) {
      out[e.key] = e.value;
    }
    return out;
  }

  static Map<String, dynamic> _mergeZkMap(Object? localRaw, Object? remoteRaw) {
    final l = _cloneMap(localRaw);
    final r = _cloneMap(remoteRaw);
    final items = _mergeListById(l['items'], r['items']);
    // Bir xil zikrda sanalgan son kamaymasin.
    for (final other in [l['items'], r['items']]) {
      if (other is! List) continue;
      for (final o in other) {
        for (final it in items) {
          if (o is! Map || it is! Map || _itemKey(o) != _itemKey(it)) continue;
          for (final k in ['c', 'r', 'tot']) {
            if (_asInt(o[k]) > _asInt(it[k])) it[k] = _asInt(o[k]);
          }
        }
      }
    }
    final day = _mergeMapShallow(l['day'], r['day']);
    return <String, dynamic>{
      'sel': l['sel'] ?? r['sel'] ?? 1,
      'items': items.isEmpty
          ? [
              {'id': 1, 'n': 'Zikr', 't': 33, 'c': 0, 'r': 0, 'tot': 0}
            ]
          : items,
      'day': day,
    };
  }

  static Map<String, dynamic> _mergePrefsMaps(
    Map<String, dynamic> local,
    Map<String, dynamic> remote,
  ) {
    final out = Map<String, dynamic>.from(remote);
    for (final e in local.entries) {
      final k = e.key;
      final lv = e.value;
      final rv = remote[k];
      if (rv == null) {
        out[k] = lv;
        continue;
      }
      if (k == 'home-timeline') {
        out[k] = _mergeTimelineJson(lv, rv);
      } else if (k == 'nd-memos' || k == 'zk-list') {
        final merged = _mergeListById(_decodeList(lv), _decodeList(rv));
        out[k] = jsonEncode(merged);
      } else if (k == 'nd-shop') {
        out[k] = _mergeShopJson(lv, rv);
      } else if (k == 'nd-v1') {
        out[k] = _mergeFocusJson(lv, rv);
      } else if (k == 'zk-total' || k == 'zk-today' || k == 'zk-count') {
        final maxVal = _asInt(lv) > _asInt(rv) ? _asInt(lv) : _asInt(rv);
        out[k] = '$maxVal';
      } else {
        out[k] = lv;
      }
    }
    return out;
  }

  static String _mergeTimelineJson(Object? localRaw, Object? remoteRaw) {
    final lCustom = SyncDataProbe.countCustomTimelineItems(localRaw);
    final rCustom = SyncDataProbe.countCustomTimelineItems(remoteRaw);
    if (lCustom > 0 && rCustom == 0) return _asJsonStr(localRaw);
    if (rCustom > 0 && lCustom == 0) return _asJsonStr(remoteRaw);
    final merged = _mergeListById(_decodeList(localRaw), _decodeList(remoteRaw));
    return jsonEncode(merged);
  }

  static String _mergeShopJson(Object? localRaw, Object? remoteRaw) {
    final l = _decodeMap(localRaw);
    final r = _decodeMap(remoteRaw);
    final own = <String>{
      ...((r['own'] as List?) ?? const []).map((e) => e.toString()),
      ...((l['own'] as List?) ?? const []).map((e) => e.toString()),
    }.toList();
    final grants = _mergeMapShallow(l['grants'], r['grants']);
    // Bonus yulduzlarni ikki marta qo'shmaslik uchun eng katta qiymatni olamiz
    // (promo grant'lar alohida dedup qilingan).
    final bonus = _asInt(l['bonus']) > _asInt(r['bonus'])
        ? _asInt(l['bonus'])
        : _asInt(r['bonus']);
    final out = _mergeMapShallow(l, r);
    out['own'] = own;
    out['grants'] = grants;
    out['bonus'] = bonus;
    if (l.containsKey('spent') || r.containsKey('spent')) {
      final ls = _asInt(l['spent']);
      final rs = _asInt(r['spent']);
      out['spent'] = ls > rs ? ls : rs;
    }
    return jsonEncode(out);
  }

  static String _mergeFocusJson(Object? localRaw, Object? remoteRaw) {
    final l = _decodeMap(localRaw);
    final r = _decodeMap(remoteRaw);
    final out = _mergeMapShallow(l, r);
    out['run'] = null; // boshqa telefondagi aktiv taymer o'tmaydi
    // Seanslarda `id` yo'q: boshlanish/tugash vaqti `t` kalit bo'ladi.
    final ses = <String, dynamic>{};
    for (final list in [r['ses'], l['ses']]) {
      if (list is! List) continue;
      for (final e in list) {
        ses[e is Map && e['t'] != null ? 't:${e['t']}' : jsonEncode(e)] = e;
      }
    }
    if (ses.isNotEmpty) {
      out['ses'] = ses.values.toList()
        ..sort((a, b) => _asInt(a is Map ? a['t'] : 0).compareTo(_asInt(b is Map ? b['t'] : 0)));
    }
    final cancels = <String, dynamic>{};
    for (final list in [r['cancels'], l['cancels']]) {
      if (list is! List) continue;
      for (final e in list) {
        cancels[e is Map && e['t'] != null ? 't:${e['t']}' : jsonEncode(e)] = e;
      }
    }
    if (cancels.isNotEmpty) out['cancels'] = cancels.values.toList();
    if (l['tasks'] is List || r['tasks'] is List) {
      out['tasks'] = _mergeListById(l['tasks'], r['tasks']);
    }
    return jsonEncode(out);
  }

  static String _itemKey(Object? item) {
    if (item is Map) {
      final id = item['id'];
      if (id != null && id.toString().isNotEmpty) return 'id:$id';
      final title = item['title'] ?? item['n'] ?? item['name'];
      final sub = item['subtitle'] ?? item['date'] ?? '';
      if (title != null) return 't:$title|$sub';
    }
    return 'j:${jsonEncode(item)}';
  }

  static int _asInt(Object? v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim()) ?? 0;
    return 0;
  }

  static Map<String, dynamic> _cloneMap(Object? raw) {
    if (raw is! Map) return <String, dynamic>{};
    return jsonDecode(jsonEncode(raw)) as Map<String, dynamic>;
  }

  static Map<String, dynamic> _decodeMap(Object? raw) {
    if (raw is Map) return _cloneMap(raw);
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final d = jsonDecode(raw);
        if (d is Map) return _cloneMap(d);
      } on FormatException {
        return <String, dynamic>{};
      }
    }
    return <String, dynamic>{};
  }

  static List<dynamic> _decodeList(Object? raw) {
    if (raw is List) return List<dynamic>.from(raw);
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final d = jsonDecode(raw);
        if (d is List) return d;
      } on FormatException {
        return const [];
      }
    }
    return const [];
  }

  static String _asJsonStr(Object? raw) => raw is String ? raw : jsonEncode(raw);
}
