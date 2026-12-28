// Do'stlar va umumiy reyting: Firestore REST (`leaderboard/{uid}`), Promo bilan bir xil Firebase kirish.
import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../promo/promo_service.dart';
import 'xp_engine.dart';

class LbRow {
  final String uid, nick, code;
  final int xp, lvl, streak;
  final Map<String, int> per;
  final bool isMe;
  const LbRow({
    required this.uid,
    required this.nick,
    required this.code,
    required this.xp,
    required this.lvl,
    required this.streak,
    required this.per,
    this.isMe = false,
  });

  /// Tanlangan davr kaliti bo'yicha ball (yo'q bo'lsa 0).
  int valueFor(String periodKey) => per[periodKey] ?? 0;

  LbRow asMe() => LbRow(uid: uid, nick: nick, code: code, xp: xp, lvl: lvl, streak: streak, per: per, isMe: true);
}

class LeaderboardService {
  final PromoService _fb;
  LeaderboardService(this._fb);

  static const _col = 'leaderboard';

  /// Do'st kodi: uid dan olingan 10 belgi (5-5 qilib ko'rsatiladi).
  static String codeFor(String uid) {
    final h = sha256.convert(utf8.encode('madeena-lb:$uid')).toString().toUpperCase();
    return h.substring(0, 10);
  }

  static String prettyCode(String code) =>
      code.length == 10 ? '${code.substring(0, 5)}-${code.substring(5)}' : code;

  static String? normalizeCode(String raw) {
    final c = raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    return RegExp(r'^[0-9A-F]{10}$').hasMatch(c) ? c : null;
  }

  Future<String> signIn({bool interactive = true}) async {
    await _fb.ensureAuth(interactive: interactive);
    final id = _fb.uid;
    if (id.isEmpty) throw Exception('Firebase akkaunt aniqlanmadi');
    return id;
  }

  // ---- Firestore qiymatlari ----
  static Map<String, dynamic> _enc(Object? v) {
    if (v is bool) return {'booleanValue': v};
    if (v is int) return {'integerValue': '$v'};
    if (v is String) return {'stringValue': v};
    if (v is DateTime) return {'timestampValue': v.toUtc().toIso8601String()};
    if (v is Map<String, Object?>) {
      return {'mapValue': {'fields': v.map((k, val) => MapEntry(k, _enc(val)))}};
    }
    return {'nullValue': null};
  }

  static Object? _dec(Object? v) {
    if (v is! Map) return null;
    if (v.containsKey('stringValue')) return v['stringValue'];
    if (v.containsKey('integerValue')) return int.tryParse('${v['integerValue']}') ?? 0;
    if (v.containsKey('doubleValue')) return (double.tryParse('${v['doubleValue']}') ?? 0).round();
    if (v.containsKey('booleanValue')) return v['booleanValue'] == true;
    if (v.containsKey('mapValue')) {
      final f = (v['mapValue'] as Map?)?['fields'];
      if (f is! Map) return <String, Object?>{};
      return f.map((k, val) => MapEntry('$k', _dec(val)));
    }
    return null;
  }

  LbRow? _row(Object? doc, String myUid) {
    if (doc is! Map) return null;
    final fields = doc['fields'];
    if (fields is! Map) return null;
    final m = fields.map((k, v) => MapEntry('$k', _dec(v)));
    final uid = '${doc['name']}'.split('/').last;
    final perRaw = m['per'];
    final per = <String, int>{};
    if (perRaw is Map) {
      perRaw.forEach((k, v) {
        if (v is int) per['$k'] = v;
      });
    }
    int n(Object? v) => v is int ? v : 0;
    return LbRow(
      uid: uid,
      nick: '${m['nick'] ?? ''}'.isEmpty ? 'Foydalanuvchi' : '${m['nick']}',
      code: '${m['code'] ?? ''}',
      xp: n(m['xp']),
      lvl: n(m['lvl']).clamp(0, kXpLevels.length - 1).toInt(),
      streak: n(m['streak']),
      per: per,
      isMe: uid == myUid,
    );
  }

  // ---- amallar ----

  /// O'z ballarimni reytingga yozadi (yaratadi yoki yangilaydi).
  Future<void> publish({required String nick, required XpSummary s}) async {
    final uid = await signIn(interactive: false);
    final fields = <String, Object?>{
      'nick': nick,
      'code': codeFor(uid),
      'xp': s.totalXp,
      'lvl': s.levelIndex,
      'streak': s.currentStreak,
      'per': Map<String, Object?>.from(s.perMap()),
      'upd': DateTime.now(),
    };
    await _fb.apiRaw('PATCH', '/$_col/${Uri.encodeComponent(uid)}', {
      'fields': fields.map((k, v) => MapEntry(k, _enc(v))),
    });
  }

  /// Reytingdan chiqish: ochiq yozuv o'chiriladi.
  Future<void> leave() async {
    final uid = await signIn();
    try {
      await _fb.apiRaw('DELETE', '/$_col/${Uri.encodeComponent(uid)}');
    } on FirestoreApiException catch (e) {
      if (e.status != 404) rethrow;
    }
  }

  /// Do'st kodi bo'yicha qidirish.
  Future<LbRow?> findByCode(String code) async {
    final uid = await signIn();
    final res = await _fb.apiRaw('POST', ':runQuery', {
      'structuredQuery': {
        'from': [
          {'collectionId': _col}
        ],
        'where': {
          'fieldFilter': {
            'field': {'fieldPath': 'code'},
            'op': 'EQUAL',
            'value': {'stringValue': code},
          }
        },
        'limit': 1,
      }
    });
    if (res is! List) return null;
    for (final x in res) {
      if (x is Map && x['document'] != null) return _row(x['document'], uid);
    }
    return null;
  }

  /// Do'stlar (va o'zim) hujjatlarini bitta so'rovda olish.
  Future<List<LbRow>> fetchFriends(List<String> friendUids) async {
    final me = await signIn();
    final ids = {me, ...friendUids}.toList();
    final root = 'projects/${FirebasePromoConfig.projectId}/databases/(default)/documents';
    final res = await _fb.apiRaw('POST', ':batchGet', {
      'documents': [for (final id in ids) '$root/$_col/$id'],
    });
    final out = <LbRow>[];
    if (res is List) {
      for (final x in res) {
        if (x is Map && x['found'] != null) {
          final r = _row(x['found'], me);
          if (r != null) out.add(r);
        }
      }
    }
    return out;
  }

  /// Tanlangan davr bo'yicha eng yaxshi 50 ta foydalanuvchi.
  Future<List<LbRow>> fetchTop(String periodKey) async {
    final me = await signIn();
    final res = await _fb.apiRaw('POST', ':runQuery', {
      'structuredQuery': {
        'from': [
          {'collectionId': _col}
        ],
        'orderBy': [
          {
            'field': {'fieldPath': 'per.$periodKey'},
            'direction': 'DESCENDING',
          }
        ],
        'limit': 50,
      }
    });
    final out = <LbRow>[];
    if (res is List) {
      for (final x in res) {
        if (x is Map && x['document'] != null) {
          final r = _row(x['document'], me);
          if (r != null) out.add(r);
        }
      }
    }
    return out;
  }
}
