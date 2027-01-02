import '../../core/models/keys.dart';
import '../../core/app_log.dart';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../../core/cloud/app_check.dart';
import '../../core/cloud/account_sync.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/storage/unified_store.dart';

/// Matches `window.ML_FB` in `index.html` and `promo.js` verbatim.
class FirebasePromoConfig {
  static const String apiKey = String.fromEnvironment(
    'ML_FB_API_KEY',
    defaultValue: 'AIzaSyBZjCn9s7IaGr6dUew0GzaZXUHGaxGZ3P4',
  );
  static const String projectId = String.fromEnvironment(
    'ML_FB_PROJECT_ID',
    defaultValue: 'madeenam',
  );
}

class PromoReward {
  final int stars;
  final List<String> items;
  final String msg;
  const PromoReward({this.stars = 0, this.items = const [], this.msg = ''});

  String describe() {
    final parts = <String>[];
    if (stars > 0) parts.add('★ $stars yulduz');
    if (items.isNotEmpty) parts.add(items.join(', '));
    return parts.isEmpty ? '—' : parts.join(' + ');
  }
}

class PromoDoc {
  final String id;
  final bool active;
  final int uses;
  final int? maxUses;
  final DateTime? expiresAt;
  final String? onlyEmail;
  final PromoReward reward;

  const PromoDoc({
    required this.id,
    required this.active,
    required this.uses,
    this.maxUses,
    this.expiresAt,
    this.onlyEmail,
    required this.reward,
  });
}

class PromoService {
  static const String _shopKey = 'nd-shop';

  final AccountSyncService _drive;
  final PrefsStore _prefs;
  final UnifiedStore _store;

  String _idToken = '';
  DateTime _idExp = DateTime.fromMillisecondsSinceEpoch(0);
  String _uid = '';
  String _email = '';

  PromoService(this._drive, this._prefs, this._store);

  /// CloudSyncService uchun mavjud Firebase Auth REST sessiyasini ulashish.
  Future<({String uid, String idToken, String email})?> ensureSession({bool interactive = false}) async {
    await _ensureAuth(interactive: interactive);
    if (_idToken.isEmpty || _uid.isEmpty) return null;
    return (uid: _uid, idToken: _idToken, email: _email);
  }

  static const _netTimeout = Duration(seconds: 15);
  static const _slowMsg = 'Internet sekin yoki ulanish yo’q. Qayta urinib ko’ring.';

  /// Har bir tarmoq so'rovi uchun kutish chegarasi (qotib qolmaslik uchun).
  Future<http.Response> _net(Future<http.Response> f) =>
      f.timeout(_netTimeout, onTimeout: () => throw Exception(_slowMsg));

  Map<String, Object?> _jsonMap(String body) {
    try {
      final d = jsonDecode(body);
      if (d is Map<String, Object?>) return d;
    } catch (err, stack) { AppLog.error(err, stack); }
    return <String, Object?>{};
  }

  String get _root =>
      'projects/${FirebasePromoConfig.projectId}/databases/(default)/documents';
  String get _base => 'https://firestore.googleapis.com/v1/$_root';

  Future<void> _ensureAuth({bool interactive = true}) async {
    // Akkaunt almashgan bo'lsa eski Firebase tokeni ishlatilmaydi.
    if (_idToken.isNotEmpty &&
        _email == (_prefs.getString(PrefsKeys.gEmail) ?? '').toLowerCase() &&
        DateTime.now().isBefore(_idExp.subtract(const Duration(seconds: 60)))) {
      return;
    }
    final googleToken = await _drive.obtainToken(interactive: interactive);
    final res = await _net(http.post(
      Uri.parse(
        'https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=${Uri.encodeComponent(FirebasePromoConfig.apiKey)}',
      ),
      headers: await appCheckHeaders(Uri.parse(
        'https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=${Uri.encodeComponent(FirebasePromoConfig.apiKey)}',
      ), {K.ContentType: 'application/json'}),
      body: jsonEncode({
        K.postBody: 'access_token=${Uri.encodeComponent(googleToken)}&providerId=google.com',
        K.requestUri: 'http://localhost',
        K.returnSecureToken: true,
        K.returnIdpCredential: true,
      }),
    ));
    final j = _jsonMap(res.body);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final msg = _errMsg(j, res.statusCode);
      throw Exception(msg);
    }
    _idToken = j[K.idToken]?.toString() ?? '';
    final expSec = int.tryParse(j[K.expiresIn]?.toString() ?? '3600') ?? 3600;
    _idExp = DateTime.now().add(Duration(seconds: expSec));
    _uid = j[K.localId]?.toString() ?? '';
    _email = (j[K.email]?.toString() ?? '').toLowerCase();
  }

  String _errMsg(Map<String, Object?> j, int status) {
    final err = j[K.error] as Map<String, Object?>?;
    final m = err?[K.message]?.toString() ?? err?[K.status]?.toString() ?? '';
    if (status == 403 || m.contains('PERMISSION_DENIED')) {
      return 'Ruxsat yo’q: kod yaroqsiz, limiti tugagan yoki allaqachon ishlatilgan';
    }
    if (RegExp(r'INVALID_IDP_RESPONSE|audience|OAUTH', caseSensitive: false).hasMatch(m)) {
      return 'Firebase Google tokenini qabul qilmadi ($m).';
    }
    return m.isEmpty ? 'Xato $status' : m;
  }

  Future<Map<String, Object?>> _api(String method, String path, [Object? body]) async {
    await _ensureAuth();
    final url = path.startsWith('http') ? path : '$_base$path';
    final headers = {
      K.Authorization: 'Bearer $_idToken',
      K.ContentType: 'application/json',
    };
    final http.Response res;
    switch (method) {
      case 'GET':
        res = await _net(http.get(Uri.parse(url), headers: await appCheckHeaders(Uri.parse(url), headers)));
        break;
      case 'POST':
        res = await _net(http.post(Uri.parse(url), headers: await appCheckHeaders(Uri.parse(url), headers), body: body != null ? jsonEncode(body) : null));
        break;
      case 'PATCH':
        res = await _net(http.patch(Uri.parse(url), headers: await appCheckHeaders(Uri.parse(url), headers), body: body != null ? jsonEncode(body) : null));
        break;
      case 'DELETE':
        res = await _net(http.delete(Uri.parse(url), headers: await appCheckHeaders(Uri.parse(url), headers)));
        break;
      default:
        throw UnsupportedError(method);
    }
    Object? j = <String, Object?>{};
    if (res.body.isNotEmpty) {
      try {
        j = jsonDecode(res.body);
      } catch (err, stack) {
        AppLog.error(err, stack);
      }
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final errMap = j is Map<String, Object?> ? j : <String, Object?>{};
      throw FirestoreApiException(_errMsg(errMap, res.statusCode), res.statusCode);
    }
    return j is Map<String, Object?> ? j : <String, Object?>{};
  }

  static Object? _dec(Object? v) {
    if (v is! Map<String, Object?>) return null;
    if (v.containsKey('stringValue')) return v[K.stringValue];
    if (v.containsKey('integerValue')) return int.tryParse(v[K.integerValue].toString()) ?? 0;
    if (v.containsKey('doubleValue')) return double.tryParse(v[K.doubleValue].toString()) ?? 0.0;
    if (v.containsKey('booleanValue')) return v[K.booleanValue] == true;
    if (v.containsKey('timestampValue')) return DateTime.tryParse(v[K.timestampValue].toString());
    if (v.containsKey('arrayValue')) {
      final arr = v[K.arrayValue] as Map?;
      final vals = (arr?[K.values] as List?) ?? [];
      return vals.map(_dec).toList();
    }
    if (v.containsKey('mapValue')) {
      final mp = v[K.mapValue] as Map?;
      final fields = (mp?[K.fields] as Map<String, Object?>?) ?? {};
      return fields.map((k, val) => MapEntry(k, _dec(val)));
    }
    return null;
  }

  static PromoDoc _decDoc(Map<String, Object?> doc) {
    final fields = (doc[K.fields] as Map<String, Object?>?) ?? {};
    final map = fields.map((k, val) => MapEntry(k, _dec(val)));
    final id = (doc[K.name]?.toString() ?? '').split('/').last;
    final rwMap = (map[K.reward] as Map<String, Object?>?) ?? {};
    final itemsRaw = (rwMap[K.items] as List?) ?? [];
    return PromoDoc(
      id: id,
      active: map[K.active] == true,
      uses: (map[K.uses] as num?)?.toInt() ?? 0,
      maxUses: (map[K.maxUses] as num?)?.toInt(),
      expiresAt: map[K.expiresAt] as DateTime?,
      onlyEmail: map[K.onlyEmail]?.toString(),
      reward: PromoReward(
        stars: (rwMap[K.stars] as num?)?.toInt() ?? 0,
        items: itemsRaw.map((e) => e.toString()).toList(),
        msg: rwMap[K.msg]?.toString() ?? '',
      ),
    );
  }

  static Map<String, Object?> _enc(Object? v) {
    if (v == null) return {K.nullValue: null};
    if (v is bool) return {K.booleanValue: v};
    if (v is int) return {K.integerValue: '$v'};
    if (v is double) return {K.doubleValue: v};
    if (v is String) return {K.stringValue: v};
    if (v is DateTime) return {K.timestampValue: v.toUtc().toIso8601String()};
    if (v is List) return {K.arrayValue: {K.values: v.map(_enc).toList()}};
    if (v is Map<String, Object?>) {
      return {K.mapValue: {K.fields: v.map((k, val) => MapEntry(k, _enc(val)))}};
    }
    return {K.stringValue: v.toString()};
  }

  String _norm(String raw) => raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');

  Future<PromoReward> redeem(String rawCode) async {
    final code = _norm(rawCode);
    if (!RegExp(r'^[A-Z0-9_-]{3,32}$').hasMatch(code)) {
      throw Exception('Kod noto’g’ri yozilgan');
    }
    await _ensureAuth();
    final Map<String, Object?> doc;
    try {
      doc = await _api('GET', '/promos/${Uri.encodeComponent(code)}');
    } on FirestoreApiException catch (e) {
      if (e.status == 404 || e.status == 403) {
        throw Exception('Bunday kod topilmadi');
      }
      rethrow;
    }

    final p = _decDoc(doc);
    if (!p.active) throw Exception('Bu kod hozir faol emas');
    if (p.expiresAt != null && p.expiresAt!.isBefore(DateTime.now())) {
      throw Exception('Kod muddati tugagan');
    }
    if (p.maxUses != null && p.uses >= p.maxUses!) {
      throw Exception('Kod limiti tugagan');
    }
    if (p.onlyEmail != null && p.onlyEmail!.isNotEmpty && p.onlyEmail!.toLowerCase() != _email) {
      throw Exception('Bu kod boshqa akkaunt uchun');
    }

    final f = (doc[K.fields] as Map<String, Object?>?) ?? {};
    final rid = '${code}_$_uid';
    final body = {
      K.writes: [
        {
          K.update: {
            K.name: '$_root/redemptions/$rid',
            K.fields: {
              K.uid: {K.stringValue: _uid},
              K.code: {K.stringValue: code},
              K.email: {K.stringValue: _email},
              K.reward: f[K.reward] ?? {K.mapValue: {K.fields: {}}},
            },
          },
          K.updateTransforms: [
            {K.fieldPath: 'at', K.setToServerValue: 'REQUEST_TIME'},
          ],
          K.currentDocument: {K.exists: false},
        },
        {
          K.update: {K.name: '$_root/promos/$code'},
          K.updateMask: {K.fieldPaths: []},
          K.updateTransforms: [
            {K.fieldPath: 'uses', K.increment: {K.integerValue: '1'}},
          ],
          K.currentDocument: {K.exists: true},
        },
      ],
    };

    try {
      await _api('POST', ':commit', body);
    } on FirestoreApiException catch (e) {
      if (e.status == 409 || e.status == 403) {
        throw Exception('Siz bu kodni allaqachon ishlatgansiz yoki limit tugagan');
      }
      rethrow;
    }

    await _applyReward(code, p.reward);
    return p.reward;
  }

  Future<bool> _applyReward(String code, PromoReward rw) async {
    Map<String, Object?> shop = {};
    try {
      final raw = _prefs.getString(_shopKey);
      if (raw != null && raw.isNotEmpty) shop = jsonDecode(raw) as Map<String, Object?>;
    } catch (err, stack) { AppLog.error(err, stack); }
    final grants = (shop[K.grants] as Map<String, Object?>?) ?? {};
    if (grants[code] != null) return false;
    final own = ((shop[K.own] as List?) ?? []).map((e) => e.toString()).toList();
    for (final k in rw.items) {
      if (!own.contains(k)) own.add(k);
    }
    final bonus = ((shop[K.bonus] as num?)?.toInt() ?? 0) + rw.stars;
    grants[code] = 1;
    shop[K.own] = own;
    shop[K.bonus] = bonus;
    shop[K.grants] = grants;
    await _prefs.setString(_shopKey, jsonEncode(shop));
    await _store.setLs(_shopKey, jsonEncode(shop));
    return true;
  }

  /// Promo akkauntini o'chiradi: avval yozuvlardagi email tozalanadi, keyin Firebase akkaunti.
  Future<void> deleteAccount() async {
    await _ensureAuth();
    final res = await _net(http.post(
      Uri.parse('$_base:runQuery'),
      headers: await appCheckHeaders(Uri.parse('$_base:runQuery'), {K.Authorization: 'Bearer $_idToken', K.ContentType: 'application/json'}),
      body: jsonEncode({
        K.structuredQuery: {
          K.from: [
            {K.collectionId: 'redemptions'}
          ],
          K.where: {
            K.fieldFilter: {
              K.field: {K.fieldPath: 'uid'},
              K.op: 'EQUAL',
              K.value: {K.stringValue: _uid},
            }
          },
        }
      }),
    ));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Akkaunt o’chirilmadi (${res.statusCode})');
    }
    for (final x in jsonDecode(res.body) as List) {
      if (x is! Map || x[K.document] is! Map) continue;
      final id = x[K.document][K.name].toString().split('/').last;
      await _api('PATCH', '/redemptions/${Uri.encodeComponent(id)}?updateMask.fieldPaths=email', {
        K.fields: {K.email: _enc('')}
      });
    }
    final del = await _net(http.post(
      Uri.parse(
        'https://identitytoolkit.googleapis.com/v1/accounts:delete?key=${Uri.encodeComponent(FirebasePromoConfig.apiKey)}',
      ),
      headers: await appCheckHeaders(Uri.parse(
        'https://identitytoolkit.googleapis.com/v1/accounts:delete?key=${Uri.encodeComponent(FirebasePromoConfig.apiKey)}',
      ), {K.ContentType: 'application/json'}),
      body: jsonEncode({K.idToken: _idToken}),
    ));
    if (del.statusCode < 200 || del.statusCode >= 300) {
      throw Exception('Akkaunt o’chirilmadi (${del.statusCode})');
    }
    _idToken = '';
    _uid = '';
    _email = '';
  }

  /// Boshqa qurilma / qayta o'rnatishdan keyin oldingi kodlarni tiklash (`promo.js` `restore()`).
  Future<int> restoreRedemptions() async {
    await _ensureAuth();
    final res = await _net(http.post(
      Uri.parse('$_base:runQuery'),
      headers: await appCheckHeaders(Uri.parse('$_base:runQuery'), {
        K.Authorization: 'Bearer $_idToken',
        K.ContentType: 'application/json',
      }),
      body: jsonEncode({
        K.structuredQuery: {
          K.from: [
            {K.collectionId: 'redemptions'}
          ],
          K.where: {
            K.fieldFilter: {
              K.field: {K.fieldPath: 'uid'},
              K.op: 'EQUAL',
              K.value: {K.stringValue: _uid},
            }
          },
          K.limit: 500,
        }
      }),
    ));
    if (res.statusCode < 200 || res.statusCode >= 300) return 0;
    Object? arr;
    try {
      arr = jsonDecode(res.body);
    } catch (caughtError, caughtStack) {
      AppLog.error(caughtError, caughtStack, 'promo_service');
      return 0;
    }
    if (arr is! List) return 0;
    var count = 0;
    for (final x in arr) {
      if (x is! Map || x[K.document] is! Map) continue;
      final doc = x[K.document] as Map<String, Object?>;
      final fields = (doc[K.fields] as Map<String, Object?>?) ?? {};
      final map = fields.map((k, val) => MapEntry(k, _dec(val)));
      final id = (doc[K.name]?.toString() ?? '').split('/').last;
      final code = (map[K.code]?.toString() ?? id.split('_').first);
      final rwMap = (map[K.reward] as Map<String, Object?>?) ?? {};
      final rw = PromoReward(
        stars: (rwMap[K.stars] as num?)?.toInt() ?? 0,
        items: ((rwMap[K.items] as List?) ?? []).map((e) => e.toString()).toList(),
        msg: rwMap[K.msg]?.toString() ?? '',
      );
      if (await _applyReward(code, rw)) count++;
    }
    return count;
  }

}

class FirestoreApiException implements Exception {
  final String message;
  final int status;
  const FirestoreApiException(this.message, this.status);
  @override
  String toString() => message;
}

final promoServiceProvider = Provider<PromoService>((ref) {
  return PromoService(
    ref.watch(accountSyncProvider.notifier),
    ref.watch(prefsStoreProvider),
    ref.watch(unifiedStoreProvider),
  );
});
