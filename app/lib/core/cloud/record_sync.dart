import '../models/keys.dart';
import 'package:flutter/foundation.dart' show compute;
import 'dart:convert';

import 'record_codec.dart';
import 'record_merge.dart';
import 'sync_models.dart';
import 'sync_outbox.dart';

typedef PackReader = Future<Map<String, dynamic>> Function();
typedef PackWriter = Future<bool> Function(
  Map<String, dynamic> pack,
  Set<String> prefKeys,
  Map<String, String> base,
);
typedef CollectionFetcher = Future<List<SyncRecord>> Function(String collection, String? sinceIso);

/// Bir sinxron sikli: navbat -> bulutdan olish -> qo'llash -> o'zgarishni yuborish.
///
/// `shadow` — server bilan oxirgi kelishilgan holat. U bilan farq = lokal o'zgarish.
class RecordSync {
  RecordSync({required this.outbox, required this.storage});

  final SyncOutbox outbox;
  final OutboxStorage storage;

  static const collections = ['tasks', 'tables', 'dates', 'timeline', 'blocks', 'memos', 'prefs', 'meta'];
  static const _maxBytes = 900000;

  /// Bulutga sig'magan (juda katta) yozuvlar soni — oxirgi siklda.
  int skipped = 0;

  /// Oxirgi siklda holat diskka yozildimi (shundan keyin bir martalik tanlov o'chiriladi).
  bool saved = false;

  Future<void> reset() => storage.write('{}');

  Future<Map<String, dynamic>> _load(String uid) async {
    final raw = await storage.read();
    if (raw != null && raw.isNotEmpty) {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      if (m[K.uid] == uid) return m;
    }
    return <String, dynamic>{K.uid: uid};
  }

  /// [flush] navbatni yuboradi; navbat bo'shamasa sikl to'xtaydi.
  Future<bool> run({
    required String uid,
    required CollectionFetcher fetch,
    required Future<void> Function() flush,
    required PackReader read,
    required PackWriter write,
    bool preferLocal = false,
    bool recovered = false,
  }) async {
    saved = false;
    skipped = 0;
    await outbox.ensureLoaded();
    // Qolgan navbat eskirgan bo'lishi mumkin. Yuborilmagan o'zgarish `shadow`da
    // belgilanmagan, shuning uchun quyida bulut bilan birlashtirilib qayta yaratiladi.
    await outbox.clearAll();
    final state = await _load(uid);
    // Lokal baza tiklangan bo'lsa eski kelishuv yaroqsiz: hammasi bulutdan qayta olinadi.
    final shadow = Map<String, String>.from((recovered ? null : state[K.rec] as Map?) ?? const {});
    final cursors = Map<String, int>.from((recovered ? null : state[K.cur] as Map?) ?? const {});
    // Jadvali hali kelmagan qatorlar keyingi siklda qayta ko'riladi.
    final remote = <String, String?>{
      ...Map<String, String>.from((recovered ? null : state[K.orph] as Map?) ?? const {}),
    };
    // Parallel fetch: birinchi sinxronni sezilarli tezlashtiradi (har kolleksiya alohida so'rov edi).
    // Firestore free limit: parallel 8 ta so'rov hali xavfsiz (kunlik o'qish limitiga nisbatan).
    Future<void> fetchCol(String col) async {
      var since = cursors[col] ?? 0;
      while (true) {
        final page = await fetch(
          col,
          since == 0 ? null : DateTime.fromMillisecondsSinceEpoch(since, isUtc: true).toIso8601String(),
        );
        for (final r in page) {
          remote[r.id] = r.isDeleted ? null : r.payload[K.j] as String?;
        }
        if (page.isEmpty || page.last.serverUpdatedAtMs <= since) break;
        since = page.last.serverUpdatedAtMs;
        if (page.length < 500) break;
      }
      cursors[col] = since;
    }
    await Future.wait(collections.map(fetchCol));
    final counters = await fetch('counters', null);

    // Eski ko'rinishdagi jadval yozuvlari ajratiladi; `legacy` — qayta yuborilishi shart.
    final legacy = <String>{};
    for (final key in shadow.keys.toList()) {
      final parts = RecordCodec.split(key, shadow[key]);
      if (parts == null) continue;
      shadow.addAll(parts);
      legacy.addAll(parts.keys);
    }
    for (final key in remote.keys.toList()) {
      final parts = RecordCodec.split(key, remote[key]);
      if (parts == null) continue;
      remote.addAll(parts);
      legacy.addAll(parts.keys);
    }

    // "Telefondagi" tanlovi faqat bulutda haqiqiy ma'lumot bo'lsa ma'noga ega.
    final replaceCloud = preferLocal && !recovered && remote.values.any((v) => v != null);

    final pack = await read();
    final local = await compute(RecordCodec.project, pack);
    final base = Map<String, String>.from(local);
    final changes = <String, String?>{};
    remote.forEach((key, r) {
      final l = local[key];
      final s = shadow[key];
      if (replaceCloud) {
        // Telefon asos: bulutdagi farq quyida ustidan yoziladi yoki o'chiriladi.
        if (r != null) shadow[key] = r;
      } else if (r == null) {
        // O'chirish ustun: eski nusxa yozuvni qaytarmaydi.
        if (l != null) changes[key] = null;
        shadow.remove(key);
      } else if (r != s) {
        if (s == null && l != null) {
          // Birinchi solishtirish: ikkala tomon qo'shiladi, ziddiyatda bulut ustun.
          if (l != r) changes[key] = RecordCodec.canonical(_fill(jsonDecode(r), jsonDecode(l)));
        } else if (l == s) {
          changes[key] = r;
        } else if (l != null && l != r) {
          changes[key] = RecordMerge.merge(s, l, r);
        }
        shadow[key] = r;
      }
    });
    final prefKeys = RecordCodec.apply(pack, changes);

    // Zikr: har qurilma faqat o'z hissasini yozadi, jami = hissalar yig'indisi.
    final own = 'zk_${outbox.deviceId}';
    var others = 0;
    for (final r in counters) {
      if (r.id != own) others += _value(r);
    }
    final prefs = (pack[K.x] as Map)[K.prefs] as Map;
    final total = int.tryParse('${prefs[K.zkTotal] ?? 0}') ?? 0;
    final lastTotal = state[K.total] as int?;
    var mine = (state[K.own] as int?) ?? 0;
    mine += lastTotal == null
        ? (total > others ? total - others : 0)
        : total - lastTotal; // manfiy: foydalanuvchi hisobni nolga tushirgan
    final newTotal = others + mine;
    if (newTotal != total) {
      prefs[K.zkTotal] = '$newTotal';
      final ls = pack[K.ls] as Map;
      if (ls.containsKey('zk-total')) ls[K.zkTotal] = '$newTotal';
      prefKeys.add('zk-total');
    }

    if ((changes.isNotEmpty || prefKeys.isNotEmpty) && !await write(pack, prefKeys, base)) {
      return false;
    }

    final after = await compute(RecordCodec.project, pack);
    final orphans = <String, String>{};
    for (final e in remote.entries) {
      final v = e.value;
      if (v != null && e.key.startsWith('row-') && changes.containsKey(e.key) && !after.containsKey(e.key)) {
        final table = (jsonDecode(v) as Map)[K.t];
        if (!after.containsKey(table)) {
          orphans[e.key] = v;
          shadow.remove(e.key); // bulutdan o'chirib yuborilmasin
        }
      }
    }
    final gone = recovered
        ? const <String>[]
        : shadow.keys.where((k) => !after.containsKey(k) && RecordCodec.deletable(k)).toList();
    // Buzilgan yoki bo'sh lokal baza bulutni tozalab yubormasin.
    // Qatorlar hisobga olinmaydi: bitta jadvalni o'chirish yuzlab qatorni o'chiradi.
    bool notRow(String k) => !k.startsWith('row-');
    final lost = gone.where(notRow).length;
    if (!replaceCloud && lost > 20 && lost > shadow.keys.where(notRow).length / 2) {
      throw StateError('Juda ko’p yozuv yo’qolgan ($lost). Sinxron to’xtatildi.');
    }
    // Bulutda hozir turgan holat: yuborish o'xshamasa shunga qaytamiz.
    final server = Map<String, String>.from(shadow)..removeWhere((k, _) => legacy.contains(k));
    var sent = (state[K.sent] as int?) ?? (state[K.own] as int?) ?? 0;
    await outbox.batch(() async {
      for (final e in after.entries) {
        if (shadow[e.key] == e.value && !legacy.contains(e.key)) continue;
        // JSON ichida JSON: qochirish belgilari hajmni oshiradi.
        final payloadBytes = utf8.encode(jsonEncode(e.value)).length;
        if (payloadBytes > _maxBytes) {
          // Jimgina o'tkazib yuborish: foydalanuvchi ma'lumotini yo'qotmaymiz,
          // lekin Firestore 1 MiB limitcha buzilmasligi uchun yubormaymiz.
          skipped++;
          // Debug: qaysi yozuv o'tkazib yuborilganini bilish uchun (AppLog ishlatilmaydi — core mustaqil).
          assert(() {
            // ignore: avoid_print
            print('RecordSync: skipped oversized doc ${e.key} ($payloadBytes bytes > $_maxBytes)');
            return true;
          }());
          continue;
        }
        await outbox.enqueue(
          collection: RecordCodec.collectionOf(e.key),
          docId: e.key,
          type: OutboxOpType.upsert,
          payload: {K.j: e.value},
        );
        shadow[e.key] = e.value;
      }
      for (final k in gone) {
        await outbox.enqueue(
          collection: RecordCodec.collectionOf(k),
          docId: k,
          type: OutboxOpType.delete,
          payload: const {},
        );
        shadow.remove(k);
      }
      if (mine != sent) {
        await outbox.enqueue(
          collection: 'counters',
          docId: own,
          type: OutboxOpType.upsert,
          payload: {K.j: '$mine'},
        );
      }
      await flush();
    });
    var counterPending = false;
    for (final op in outbox.ops) {
      if (op.collection == 'counters') {
        counterPending = true;
        continue;
      }
      final old = server[op.docId];
      if (old == null) {
        shadow.remove(op.docId);
      } else {
        shadow[op.docId] = old;
      }
    }
    if (!counterPending) sent = mine;
    await storage.write(jsonEncode({
      K.uid: uid,
      K.rec: shadow,
      K.orph: orphans,
      K.cur: cursors,
      K.own: mine,
      K.sent: sent,
      K.total: newTotal,
    }));
    saved = true;
    return outbox.isEmpty;
  }

  /// [base] (bulut) ustiga [extra] (telefon)dagi yetishmayotgan narsalarni qo'shadi.
  static Object? _fill(Object? base, Object? extra) {
    if (base is Map && extra is Map) {
      final out = Map<String, dynamic>.from(base);
      for (final e in extra.entries) {
        final k = '${e.key}';
        out[k] = out.containsKey(k) ? _fill(out[k], e.value) : e.value;
      }
      return out;
    }
    if (base is List && extra is List) {
      String id(Object? v) => v is Map && v[K.id] != null ? 'id:${v[K.id]}' : RecordCodec.canonical(v);
      final seen = base.map(id).toSet();
      return [...base, ...extra.where((e) => !seen.contains(id(e)))];
    }
    if (base is num && extra is num) return base > extra ? base : extra;
    if (base is String && extra is String && base.startsWith('{') && extra.startsWith('{')) {
      try {
        return RecordCodec.canonical(_fill(jsonDecode(base), jsonDecode(extra)));
      } on FormatException {
        return base;
      }
    }
    return base;
  }

  static int _value(SyncRecord r) => int.tryParse('${r.payload[K.j] ?? 0}') ?? 0;
}
