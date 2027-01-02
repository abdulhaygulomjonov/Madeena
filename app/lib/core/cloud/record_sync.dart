import '../models/keys.dart';
import '../app_log.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:crypto/crypto.dart';
import 'dart:convert';

import 'record_codec.dart';
import 'record_merge.dart';
import 'sync_models.dart';
import 'sync_outbox.dart';

typedef PackReader = Future<Map<String, Object?>> Function();
typedef PackWriter = Future<bool> Function(
  Map<String, Object?> pack,
  Set<String> prefKeys,
  Map<String, String> base,
);
typedef CollectionFetcher = Future<List<SyncRecord>> Function(String collection, String? sinceIso);

/// Bir sinxron sikli: navbat -> bulutdan olish -> qo'llash -> o'zgarishni yuborish.
///
/// `shadow` — server bilan oxirgi kelishilgan holat. U bilan farq = lokal o'zgarish.
class RecordSync {
  /// Oversized documents skipped on the latest sync pass (UI status indicator).
  static int lastSkippedCount = 0;
  RecordSync({required this.outbox, required this.storage});

  final SyncOutbox outbox;
  final OutboxStorage storage;

  static const collections = ['tasks', 'tables', 'dates', 'timeline', 'blocks', 'memos', 'prefs', 'meta'];
  static const _maxBytes = 900000;

  /// Bulutga sig'magan (juda katta) yozuvlar soni — oxirgi siklda.
  int skipped = 0;

  /// Oxirgi siklda holat diskka yozildimi (shundan keyin bir martalik tanlov o'chiriladi).
  bool saved = false;
  bool _stateRecovered = false;

  static bool _stringMap(Object? value) =>
      value is Map && value.keys.every((k) => k is String) && value.values.every((v) => v is String);
  static bool _numberMap(Object? value) =>
      value is Map && value.keys.every((k) => k is String) && value.values.every((v) => v is num);

  Future<void> reset() => storage.write('{}');

  Future<Map<String, Object?>> _load(String uid) async {
    _stateRecovered = false;
    String? raw;
    try {
      raw = await storage.read();
    } catch (err, st) {
      AppLog.error(err, st, 'record_sync');
      _stateRecovered = true;
      if (storage is FileOutboxStorage) {
        try { await (storage as FileOutboxStorage).quarantine(); } catch (err, st) { AppLog.error(err, st, 'record_sync'); }
      }
      await storage.write('{}');
      return <String, Object?>{K.uid: uid};
    }
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final decoded = await compute(jsonDecode, raw);
        if (decoded is! Map) throw const FormatException('Shadow root is not an object');
        final m = Map<String, Object?>.from(decoded);
        if (m[K.uid] == uid) {
          if (m[K.rec] != null && !_stringMap(m[K.rec])) {
            throw const FormatException('Invalid shadow records');
          }
          if (m[K.cur] != null && !_numberMap(m[K.cur])) {
            throw const FormatException('Invalid sync cursors');
          }
          if (m[K.orph] != null && !_stringMap(m[K.orph])) {
            throw const FormatException('Invalid orphan records');
          }
          if (m[K.own] != null && m[K.own] is! int) {
            throw const FormatException('Invalid local counter');
          }
          if (m[K.total] != null && m[K.total] is! int) {
            throw const FormatException('Invalid total counter');
          }
          if (m[K.lastFullSyncAtMs] != null && m[K.lastFullSyncAtMs] is! num) {
            throw const FormatException('Invalid full-sync timestamp');
          }
          if (m[K.zkEpoch] != null && m[K.zkEpoch] is! num) {
            throw const FormatException('Invalid zikr generation');
          }
          return m;
        }
      } catch (err, st) {
        AppLog.error(err, st, 'record_sync');
        _stateRecovered = true;
        // Fayl saqlanib qoladi; avtomatik qayta yozishdan oldin karantinga olinadi.
        if (storage is FileOutboxStorage) {
          try { await (storage as FileOutboxStorage).quarantine(); } catch (err, st) { AppLog.error(err, st, 'record_sync'); }
        }
        await storage.write('{}');
      }
    }
    return <String, Object?>{K.uid: uid};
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
    // Navbatni bulut holati o'qilmaguncha saqlaymiz. Shunda jarayon o'rtasida
    // to'xtash eski operatsiyalarni erta yo'qotmaydi; merge'dan keyin yangidan quriladi.
    final state = await _load(uid);
    final wasRecovered = recovered || _stateRecovered;
    // Lokal baza tiklangan bo'lsa eski kelishuv yaroqsiz: hammasi bulutdan qayta olinadi.
    final shadow = Map<String, String>.from((wasRecovered ? null : state[K.rec] as Map?) ?? const {});
    final cursors = Map<String, int>.from((wasRecovered ? null : state[K.cur] as Map?) ?? const {});
    // 180 kundan ko'p offline bo'lgan qurilma incremental cursorga ishonmaydi:
    // TTL eski tombstone'larni tozalagan bo'lishi mumkin. To'liq reconciliation qilamiz.
    final lastFullSync = (state[K.lastFullSyncAtMs] as num?)?.toInt() ?? 0;
    final staleDevice = lastFullSync == 0
        ? cursors.isNotEmpty
        : DateTime.now().millisecondsSinceEpoch - lastFullSync > const Duration(days: 180).inMilliseconds;
    if (staleDevice || wasRecovered) cursors.clear();
    // Jadvali hali kelmagan qatorlar keyingi siklda qayta ko'riladi.
    final remote = <String, String?>{
      ...Map<String, String>.from((wasRecovered ? null : state[K.orph] as Map?) ?? const {}),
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

    remote.removeWhere((k, _) => RecordCodec.localOnly(k));
    shadow.removeWhere((k, _) => RecordCodec.localOnly(k));

    // "Telefondagi" tanlovi faqat bulutda haqiqiy ma'lumot bo'lsa ma'noga ega.
    final replaceCloud = preferLocal && !wasRecovered && remote.values.any((v) => v != null);

    final pack = await read();
    final local = await compute(RecordCodec.project, pack);
    final base = Map<String, String>.from(local);
    final readPrefs = (pack[K.x] as Map)[K.prefs] as Map;
    base[RecordCodec.zikrStampKey] = RecordCodec.zikrStamp((k) => readPrefs[k]);
    final changes = <String, String?>{};
    final conflictCopies = <Map<String, Object?>>[];
    if (staleDevice && !replaceCloud) {
      // TTL muddati o'tib ketgan tombstone'lar endi bulutdan kelmaydi.
      // Faqat oxirgi shadow bilan aynan bir xil bo'lgan lokal nusxani o'chiramiz;
      // offline paytida o'zgargan lokal yozuvni saqlab, keyin bulutga yuboramiz.
      for (final key in shadow.keys.toList()) {
        if (!remote.containsKey(key) && local[key] == shadow[key]) {
          changes[key] = null;
          shadow.remove(key);
        }
      }
    }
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
          if (l != r) {
            conflictCopies.add({
              'key': key,
              'at': DateTime.now().toUtc().toIso8601String(),
              'base': null,
              'local': l,
              'remote': r,
            });
            changes[key] = RecordCodec.canonical(_fill(jsonDecode(r), jsonDecode(l)));
          }
        } else if (l == s) {
          changes[key] = r;
        } else if (l != null && l != r) {
          // Ikkala tomon ham oxirgi kelishilgan nusxadan o'zgargan: yutqazgan
          // telefon nusxasini foydalanuvchi keyin tiklay olishi uchun saqlaymiz.
          conflictCopies.add({
            'key': key,
            'at': DateTime.now().toUtc().toIso8601String(),
            'base': s,
            'local': l,
            'remote': r,
          });
          changes[key] = RecordMerge.merge(s, l, r);
        }
        shadow[key] = r;
      }
    });
    final prefKeys = RecordCodec.apply(pack, changes);
    if (conflictCopies.isNotEmpty) {
      final x = pack[K.x] as Map;
      final prefs = x[K.prefs] as Map;
      final oldRaw = prefs[K.syncConflicts];
      List<Object?> archive;
      try {
        final decoded = oldRaw is String ? jsonDecode(oldRaw) : oldRaw;
        archive = decoded is List ? List<Object?>.from(decoded) : <Object?>[];
      } catch (e, st) {
        AppLog.error(e, st, 'record_sync.conflicts');
        archive = <Object?>[];
      }
      archive.addAll(conflictCopies);
      if (archive.length > 100) archive = archive.sublist(archive.length - 100);
      prefs[K.syncConflicts] = jsonEncode(archive);
      final ls = pack[K.ls] as Map;
      if (ls.containsKey('sync-conflicts')) ls[K.syncConflicts] = prefs[K.syncConflicts];
      prefKeys.add('sync-conflicts');
    }

    // Bulut holati o'qildi va record merge hisoblandi: endi eski navbatni
    // qayta qurish mumkin. Bu nuqtadan keyin yangi counter operatsiyalari yo'qolmaydi.
    await outbox.clearAll();

    // Zikr hisoblari generation bilan yuritiladi. Jami hisobni nolga tushirish
    // reset marker yaratadi; eski qurilma hissalari yangi avlodga qo'shilmaydi.
    final own = 'zk_${outbox.deviceId}';
    final prefs = (pack[K.x] as Map)[K.prefs] as Map;
    final ls = pack[K.ls] as Map;
    final remoteReset = counters
        .where((r) => r.id == 'zk_reset')
        .map((r) => int.tryParse('${r.payload[K.epoch] ?? r.payload[K.j] ?? 0}') ?? 0)
        .fold<int>(0, (a, b) => a > b ? a : b);
    final localEpoch = (state[K.zkEpoch] as num?)?.toInt() ?? 0;
    final resetRequest = int.tryParse('${prefs[K.zkResetRequest] ?? 0}') ?? 0;
    final localTotal = int.tryParse('${prefs[K.zkTotal] ?? 0}') ?? 0;
    final previousTotal = (state[K.total] as num?)?.toInt();
    // Calculate other devices' contributions before deriving a legacy local seed.
    // Only contributions in the active reset generation are counted.
    var others = 0;
    final provisionalEpoch = remoteReset > localEpoch ? remoteReset : localEpoch;
    for (final r in counters) {
      if (!r.id.startsWith('zk_') || r.id == 'zk_reset') continue;
      final generation = (r.payload[K.generation] as num?)?.toInt() ?? 0;
      if (generation != provisionalEpoch || r.id == own) continue;
      others += _value(r);
    }
    // Old app builds reset only zk-total. Treat a backwards local move as a
    // reset request too, preserving compatibility during rolling upgrades.
    final legacyReset = previousTotal != null && localTotal < previousTotal && resetRequest == 0;
    final resetNow = resetRequest > localEpoch || legacyReset;
    final epoch = resetNow
        ? (DateTime.now().millisecondsSinceEpoch > remoteReset
            ? DateTime.now().millisecondsSinceEpoch
            : remoteReset + 1)
        : (remoteReset > localEpoch ? remoteReset : localEpoch);
    final remoteResetObserved = remoteReset > localEpoch;
    var pendingTotal = int.tryParse('${prefs[K.zkPending] ?? 0}') ?? 0;
    if (pendingTotal < 0) pendingTotal = 0;
    final storedOwn = (state[K.own] as num?)?.toInt();
    final previousOwn = storedOwn != null && storedOwn >= 0 ? storedOwn : null;
    // `zk-total` kutilayotgan bosishlarni ham o'z ichiga oladi: ikki marta qo'shmaymiz.
    final unsynced = localTotal - others - pendingTotal;
    final seededOwn = previousOwn ?? (unsynced > 0 ? unsynced : 0);
    final legacyDelta = previousTotal == null ? 0 : localTotal - previousTotal;
    final localIncrement = pendingTotal > 0 ? pendingTotal : (legacyDelta > 0 ? legacyDelta : 0);
    // Holat fayli yo'qolgan, lekin bulutda shu qurilmaning joriy avlod hissasi bor.
    final ownRemote = counters.where((r) => r.id == own).toList();
    final ownRemoteValue = ownRemote.isEmpty ? -1 : _value(ownRemote.last);
    final ownRemoteEpoch = ownRemote.isEmpty
        ? -1
        : ((ownRemote.last.payload[K.generation] as num?)?.toInt() ?? 0);
    final lostOwn = !resetNow && previousOwn == null && ownRemoteValue >= 0 && ownRemoteEpoch == epoch;
    final mine = lostOwn
        ? ownRemoteValue + localIncrement
        : (resetNow || remoteResetObserved)
            ? localIncrement
            : seededOwn + localIncrement;
    if (epoch != provisionalEpoch) {
      others = 0;
      for (final r in counters) {
        if (!r.id.startsWith('zk_') || r.id == 'zk_reset' || r.id == own) continue;
        final generation = (r.payload[K.generation] as num?)?.toInt() ?? 0;
        if (generation == epoch) others += _value(r);
      }
    }
    final newTotal = others + mine;
    if (newTotal.toString() != '${prefs[K.zkTotal] ?? 0}') {
      prefs[K.zkTotal] = '$newTotal';
      if (ls.containsKey('zk-total')) ls[K.zkTotal] = '$newTotal';
      prefKeys.add('zk-total');
    }
    // A reset marker is written before/with this device's new-generation value.
    if (resetNow) {
      await outbox.enqueue(
        collection: 'counters', docId: 'zk_reset', type: OutboxOpType.upsert,
        payload: {'epoch': epoch, K.j: '$epoch'},
      );
    }
    if (ownRemoteValue != mine || ownRemoteEpoch != epoch) {
      await outbox.enqueue(
        collection: 'counters', docId: own, type: OutboxOpType.upsert,
        payload: {K.j: '$mine', 'generation': epoch},
      );
    }

    Map<String, int> readCounts(Object? raw) {
      int count(Object? value) {
        final parsed = value is num ? value.toInt() : int.tryParse('$value') ?? 0;
        return parsed < 0 ? 0 : parsed;
      }
      try {
        final decoded = raw is String ? jsonDecode(raw) : raw;
        if (decoded is Map) {
          return {for (final e in decoded.entries) '${e.key}': count(e.value)};
        }
      } catch (err, st) {
        AppLog.error(err, st, 'record_sync');
      }
      return <String, int>{};
    }
    final ownPerZikr = readCounts(prefs[K.zkPerOwn]);
    final pendingPerZikr = readCounts(prefs[K.zkPerPending]);
    if (lostOwn) {
      for (final r in counters) {
        if (!r.id.startsWith('zkp_') || !r.id.endsWith('_${outbox.deviceId}')) continue;
        if (((r.payload[K.generation] as num?)?.toInt() ?? 0) != epoch) continue;
        final name = r.payload[K.name]?.toString() ?? '';
        final value = _value(r);
        if (name.isNotEmpty && value > (ownPerZikr[name] ?? 0)) ownPerZikr[name] = value;
      }
    } else if (resetNow || remoteResetObserved) {
      ownPerZikr
        ..clear()
        ..addAll(pendingPerZikr);
    }
    final perZikrTotals = <String, int>{};
    final remotePerZikrOwn = <String, int>{};
    for (final r in counters) {
      if (!r.id.startsWith('zkp_')) continue;
      final generation = (r.payload[K.generation] as num?)?.toInt() ?? 0;
      if (generation != epoch) continue;
      final name = r.payload[K.name]?.toString() ?? '';
      if (name.isEmpty) continue;
      final value = _value(r);
      perZikrTotals[name] = (perZikrTotals[name] ?? 0) + value;
      if (r.id.endsWith('_${outbox.deviceId}')) remotePerZikrOwn[name] = value;
    }
    for (final e in ownPerZikr.entries.toList()) {
      final safe = e.value < 0 ? 0 : e.value;
      final remoteValue = remotePerZikrOwn[e.key];
      if (remoteValue != safe || (remoteValue != null && remoteResetObserved)) {
        final digest = sha1.convert(utf8.encode(e.key)).toString().substring(0, 20);
        await outbox.enqueue(
          collection: 'counters', docId: 'zkp_${digest}_${outbox.deviceId}',
          type: OutboxOpType.upsert,
          payload: {K.j: '$safe', 'name': e.key, 'generation': epoch},
        );
      }
      perZikrTotals[e.key] = (perZikrTotals[e.key] ?? 0) +
          (safe - (remoteValue ?? 0));
    }
    // If reset occurred, old per-zikr remote docs are ignored; new totals contain
    // only this device's post-reset pending contributions plus current-generation peers.
    // Faqat haqiqatan o'zgargan qiymat yoziladi. Aks holda har sikl butun bazani qayta
    // yozadi, ekranlarni yangilaydi va yangi sinxronni chaqiradi.
    void putCounts(String key, Map<String, int> next) {
      final old = readCounts(prefs[key] ?? '{}');
      if (old.length == next.length && next.entries.every((e) => old[e.key] == e.value)) return;
      prefs[key] = jsonEncode(next);
      prefKeys.add(key);
    }
    putCounts(K.zkPerOwn, ownPerZikr);
    putCounts(K.zkPerCount, perZikrTotals);
    putCounts(K.zkPerPending, <String, int>{});
    if ('${prefs[K.zkPending] ?? 0}' != '0') {
      prefs[K.zkPending] = '0';
      prefKeys.add(K.zkPending);
    }
    if (resetNow) {
      prefs[K.zkResetRequest] = '0';
      prefKeys.add(K.zkResetRequest);
    }
    if (ls.containsKey('zk-per-count') && prefKeys.contains(K.zkPerCount)) {
      ls[K.zkPerCount] = prefs[K.zkPerCount];
    }

    if ((changes.isNotEmpty || prefKeys.isNotEmpty) && !await write(pack, prefKeys, base)) {
      return false;
    }
    // Zikr holatini darhol saqlaymiz: yuborish paytida ilova yopilsa,
    // boshqa qurilmalar hissasi keyingi siklda "lokal" deb qayta qo'shilmasin.
    await storage.write(await compute(jsonEncode, <String, Object?>{
      ...state,
      K.uid: uid,
      K.own: mine,
      K.total: newTotal,
      'zkEpoch': epoch,
    }));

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
    final gone = wasRecovered
        ? const <String>[]
        : shadow.keys.where((k) => !after.containsKey(k) && RecordCodec.deletable(k)).toList();
    // Buzilgan yoki bo'sh lokal baza bulutni tozalab yubormasin.
    // Qatorlar hisobga olinmaydi: bitta jadvalni o'chirish yuzlab qatorni o'chiradi.
    bool notRow(String k) => !k.startsWith('row-');
    final lost = gone.where(notRow).length;
    if (!replaceCloud && lost > 20 && lost > shadow.keys.where(notRow).length / 2) {
      throw StateError("Juda ko'p yozuv yo'qolgan ($lost). Sinxron to'xtatildi.");
    }
    // Bulutda hozir turgan holat: yuborish o'xshamasa shunga qaytamiz.
    final server = Map<String, String>.from(shadow)..removeWhere((k, _) => legacy.contains(k));
    await outbox.batch(() async {
      for (final e in after.entries) {
        if (shadow[e.key] == e.value && !legacy.contains(e.key)) continue;
        // JSON ichida JSON: qochirish belgilari hajmni oshiradi.
        final payloadBytes = utf8.encode(jsonEncode(e.value)).length;
        if (payloadBytes > _maxBytes) {
          // Jimgina o'tkazib yuborish: foydalanuvchi ma'lumotini yo'qotmaymiz,
          // lekin Firestore 1 MiB limitcha buzilmasligi uchun yubormaymiz.
          skipped++;
          lastSkippedCount = skipped;
          AppLog.error(
            StateError('RecordSync: skipped oversized doc ${e.key} ($payloadBytes bytes > $_maxBytes)'),
            null,
            'record_sync.oversized',
          );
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
      await flush();
    });
    for (final op in outbox.ops) {
      if (op.collection == 'counters') continue;
      final old = server[op.docId];
      if (old == null) {
        shadow.remove(op.docId);
      } else {
        shadow[op.docId] = old;
      }
    }
    await storage.write(await compute(jsonEncode, <String, Object?>{
      K.uid: uid,
      K.rec: shadow,
      K.orph: orphans,
      K.cur: cursors,
      K.own: mine,
      K.sent: mine,
      K.total: newTotal,
      'zkEpoch': epoch,
      'lastFullSyncAtMs': DateTime.now().millisecondsSinceEpoch,
    }));
    saved = true;
    return outbox.isEmpty;
  }

  /// [base] (bulut) ustiga [extra] (telefon)dagi yetishmayotgan narsalarni qo'shadi.
  static Object? _fill(Object? base, Object? extra) {
    if (base is Map && extra is Map) {
      final out = Map<String, Object?>.from(base);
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

  static int _value(SyncRecord r) {
    final value = int.tryParse('${r.payload[K.j] ?? 0}') ?? 0;
    return value < 0 ? 0 : value;
  }
}
