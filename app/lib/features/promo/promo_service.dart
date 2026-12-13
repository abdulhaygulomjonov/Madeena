import '../../core/app_log.dart';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../../core/cloud/drive_sync.dart';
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
  static const String adminEmail = String.fromEnvironment(
    'ML_FB_ADMIN',
    defaultValue: 'abdulkhay.gulomjonov@gmail.com',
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

  final DriveSyncService _drive;
  final PrefsStore _prefs;
  final UnifiedStore _store;

  String _idToken = '';
  DateTime _idExp = DateTime.fromMillisecondsSinceEpoch(0);
  String _uid = '';
  String _email = '';

  PromoService(this._drive, this._prefs, this._store);

  static const _netTimeout = Duration(seconds: 15);
  static const _slowMsg = 'Internet sekin yoki ulanish yo’q. Qayta urinib ko’ring.';

  /// Har bir tarmoq so'rovi uchun kutish chegarasi (qotib qolmaslik uchun).
  Future<http.Response> _net(Future<http.Response> f) =>
      f.timeout(_netTimeout, onTimeout: () => throw Exception(_slowMsg));

  Map<String, dynamic> _jsonMap(String body) {
    try {
      final d = jsonDecode(body);
      if (d is Map<String, dynamic>) return d;
    } catch (err, stack) { AppLog.error(err, stack); }
    return <String, dynamic>{};
  }

  bool get isAdminLocal {
    final adm = FirebasePromoConfig.adminEmail.toLowerCase();
    final e1 = (_prefs.getString(PrefsKeys.gEmail) ?? '').trim().toLowerCase();
    final e2 = (_store.getLs('g-email') ?? '').trim().toLowerCase();
    final e3 = _email.trim().toLowerCase();
    return e1 == adm || e2 == adm || e3 == adm;
  }

  String get _root =>
      'projects/${FirebasePromoConfig.projectId}/databases/(default)/documents';
  String get _base => 'https://firestore.googleapis.com/v1/$_root';

  Future<void> _ensureAuth({bool interactive = true}) async {
    if (_idToken.isNotEmpty &&
        DateTime.now().isBefore(_idExp.subtract(const Duration(seconds: 60)))) {
      return;
    }
    final googleToken = await _drive.obtainToken(interactive: interactive);
    final res = await _net(http.post(
      Uri.parse(
        'https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=${Uri.encodeComponent(FirebasePromoConfig.apiKey)}',
      ),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'postBody': 'access_token=${Uri.encodeComponent(googleToken)}&providerId=google.com',
        'requestUri': 'http://localhost',
        'returnSecureToken': true,
        'returnIdpCredential': true,
      }),
    ));
    final j = _jsonMap(res.body);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final msg = _errMsg(j, res.statusCode);
      throw Exception(msg);
    }
    _idToken = j['idToken']?.toString() ?? '';
    final expSec = int.tryParse(j['expiresIn']?.toString() ?? '3600') ?? 3600;
    _idExp = DateTime.now().add(Duration(seconds: expSec));
    _uid = j['localId']?.toString() ?? '';
    _email = (j['email']?.toString() ?? '').toLowerCase();
  }

  String _errMsg(Map<String, dynamic> j, int status) {
    final err = j['error'] as Map<String, dynamic>?;
    final m = err?['message']?.toString() ?? err?['status']?.toString() ?? '';
    if (status == 403 || m.contains('PERMISSION_DENIED')) {
      return 'Ruxsat yo’q: kod yaroqsiz, limiti tugagan yoki allaqachon ishlatilgan';
    }
    if (RegExp(r'INVALID_IDP_RESPONSE|audience|OAUTH', caseSensitive: false).hasMatch(m)) {
      return 'Firebase Google tokenini qabul qilmadi ($m).';
    }
    return m.isEmpty ? 'Xato $status' : m;
  }

  /// Boshqa xizmatlar (reyting) uchun: Firebase'ga kirgan holatni ta'minlaydi.
  /// `interactive: false` — Google oynasini ochmaydi (fon sinxroni uchun).
  Future<void> ensureAuth({bool interactive = true}) => _ensureAuth(interactive: interactive);

  /// Firebase foydalanuvchi identifikatori (kirgandan keyin).
  String get uid => _uid;

  Future<Map<String, dynamic>> _api(String method, String path, [Object? body]) async {
    final j = await apiRaw(method, path, body);
    return j is Map<String, dynamic> ? j : <String, dynamic>{};
  }

  /// Firestore REST so'rovi; javob Map yoki List (`:runQuery`, `:batchGet`) bo'lishi mumkin.
  Future<dynamic> apiRaw(String method, String path, [Object? body]) async {
    await _ensureAuth();
    final url = path.startsWith('http') ? path : '$_base$path';
    final headers = {
      'Authorization': 'Bearer $_idToken',
      'Content-Type': 'application/json',
    };
    final http.Response res;
    switch (method) {
      case 'GET':
        res = await _net(http.get(Uri.parse(url), headers: headers));
        break;
      case 'POST':
        res = await _net(http.post(Uri.parse(url), headers: headers, body: body != null ? jsonEncode(body) : null));
        break;
      case 'PATCH':
        res = await _net(http.patch(Uri.parse(url), headers: headers, body: body != null ? jsonEncode(body) : null));
        break;
      case 'DELETE':
        res = await _net(http.delete(Uri.parse(url), headers: headers));
        break;
      default:
        throw UnsupportedError(method);
    }
    dynamic j = <String, dynamic>{};
    if (res.body.isNotEmpty) {
      try {
        j = jsonDecode(res.body);
      } catch (err, stack) {
        AppLog.error(err, stack);
      }
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final errMap = j is Map<String, dynamic> ? j : <String, dynamic>{};
      throw FirestoreApiException(_errMsg(errMap, res.statusCode), res.statusCode);
    }
    return j;
  }

  static dynamic _dec(dynamic v) {
    if (v is! Map<String, dynamic>) return null;
    if (v.containsKey('stringValue')) return v['stringValue'];
    if (v.containsKey('integerValue')) return int.tryParse(v['integerValue'].toString()) ?? 0;
    if (v.containsKey('doubleValue')) return double.tryParse(v['doubleValue'].toString()) ?? 0.0;
    if (v.containsKey('booleanValue')) return v['booleanValue'] == true;
    if (v.containsKey('timestampValue')) return DateTime.tryParse(v['timestampValue'].toString());
    if (v.containsKey('arrayValue')) {
      final vals = (v['arrayValue']?['values'] as List?) ?? [];
      return vals.map(_dec).toList();
    }
    if (v.containsKey('mapValue')) {
      final fields = (v['mapValue']?['fields'] as Map<String, dynamic>?) ?? {};
      return fields.map((k, val) => MapEntry(k, _dec(val)));
    }
    return null;
  }

  static PromoDoc _decDoc(Map<String, dynamic> doc) {
    final fields = (doc['fields'] as Map<String, dynamic>?) ?? {};
    final map = fields.map((k, val) => MapEntry(k, _dec(val)));
    final id = (doc['name']?.toString() ?? '').split('/').last;
    final rwMap = (map['reward'] as Map<String, dynamic>?) ?? {};
    final itemsRaw = (rwMap['items'] as List?) ?? [];
    return PromoDoc(
      id: id,
      active: map['active'] == true,
      uses: (map['uses'] as num?)?.toInt() ?? 0,
      maxUses: (map['maxUses'] as num?)?.toInt(),
      expiresAt: map['expiresAt'] as DateTime?,
      onlyEmail: map['onlyEmail']?.toString(),
      reward: PromoReward(
        stars: (rwMap['stars'] as num?)?.toInt() ?? 0,
        items: itemsRaw.map((e) => e.toString()).toList(),
        msg: rwMap['msg']?.toString() ?? '',
      ),
    );
  }

  static Map<String, dynamic> _enc(dynamic v) {
    if (v == null) return {'nullValue': null};
    if (v is bool) return {'booleanValue': v};
    if (v is int) return {'integerValue': '$v'};
    if (v is double) return {'doubleValue': v};
    if (v is String) return {'stringValue': v};
    if (v is DateTime) return {'timestampValue': v.toUtc().toIso8601String()};
    if (v is List) return {'arrayValue': {'values': v.map(_enc).toList()}};
    if (v is Map<String, dynamic>) {
      return {'mapValue': {'fields': v.map((k, val) => MapEntry(k, _enc(val)))}};
    }
    return {'stringValue': v.toString()};
  }

  String _norm(String raw) => raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');

  Future<PromoReward> redeem(String rawCode) async {
    final code = _norm(rawCode);
    if (!RegExp(r'^[A-Z0-9_-]{3,32}$').hasMatch(code)) {
      throw Exception('Kod noto’g’ri yozilgan');
    }
    await _ensureAuth();
    final Map<String, dynamic> doc;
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

    final f = (doc['fields'] as Map<String, dynamic>?) ?? {};
    final rid = '${code}_$_uid';
    final body = {
      'writes': [
        {
          'update': {
            'name': '$_root/redemptions/$rid',
            'fields': {
              'uid': {'stringValue': _uid},
              'code': {'stringValue': code},
              'email': {'stringValue': _email},
              'reward': f['reward'] ?? {'mapValue': {'fields': {}}},
            },
          },
          'updateTransforms': [
            {'fieldPath': 'at', 'setToServerValue': 'REQUEST_TIME'},
          ],
          'currentDocument': {'exists': false},
        },
        {
          'update': {'name': '$_root/promos/$code'},
          'updateMask': {'fieldPaths': []},
          'updateTransforms': [
            {'fieldPath': 'uses', 'increment': {'integerValue': '1'}},
          ],
          'currentDocument': {'exists': true},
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
    Map<String, dynamic> shop = {};
    try {
      final raw = _prefs.getString(_shopKey);
      if (raw != null && raw.isNotEmpty) shop = jsonDecode(raw) as Map<String, dynamic>;
    } catch (err, stack) { AppLog.error(err, stack); }
    final grants = (shop['grants'] as Map<String, dynamic>?) ?? {};
    if (grants[code] != null) return false;
    final own = ((shop['own'] as List?) ?? []).map((e) => e.toString()).toList();
    for (final k in rw.items) {
      if (!own.contains(k)) own.add(k);
    }
    final bonus = ((shop['bonus'] as num?)?.toInt() ?? 0) + rw.stars;
    grants[code] = 1;
    shop['own'] = own;
    shop['bonus'] = bonus;
    shop['grants'] = grants;
    await _prefs.setString(_shopKey, jsonEncode(shop));
    await _store.setLs(_shopKey, jsonEncode(shop));
    return true;
  }

  /// Promo akkauntini o'chiradi: avval yozuvlardagi email tozalanadi, keyin Firebase akkaunti.
  Future<void> deleteAccount() async {
    await _ensureAuth();
    // Reytingdagi ochiq yozuv (laqab va ballar) ham o'chiriladi.
    try {
      await _api('DELETE', '/leaderboard/${Uri.encodeComponent(_uid)}');
    } catch (err, stack) {
      AppLog.error(err, stack, 'promo_service');
    }
    final res = await _net(http.post(
      Uri.parse('$_base:runQuery'),
      headers: {'Authorization': 'Bearer $_idToken', 'Content-Type': 'application/json'},
      body: jsonEncode({
        'structuredQuery': {
          'from': [
            {'collectionId': 'redemptions'}
          ],
          'where': {
            'fieldFilter': {
              'field': {'fieldPath': 'uid'},
              'op': 'EQUAL',
              'value': {'stringValue': _uid},
            }
          },
        }
      }),
    ));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Akkaunt o’chirilmadi (${res.statusCode})');
    }
    for (final x in jsonDecode(res.body) as List) {
      if (x is! Map || x['document'] is! Map) continue;
      final id = x['document']['name'].toString().split('/').last;
      await _api('PATCH', '/redemptions/${Uri.encodeComponent(id)}?updateMask.fieldPaths=email', {
        'fields': {'email': _enc('')}
      });
    }
    final del = await _net(http.post(
      Uri.parse(
        'https://identitytoolkit.googleapis.com/v1/accounts:delete?key=${Uri.encodeComponent(FirebasePromoConfig.apiKey)}',
      ),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'idToken': _idToken}),
    ));
    if (del.statusCode < 200 || del.statusCode >= 300) {
      throw Exception('Akkaunt o’chirilmadi (${del.statusCode})');
    }
    _idToken = '';
    _uid = '';
    _email = '';
  }

  Future<List<PromoDoc>> listPromos() async {
    await _ensureAuth();
    if (_email != FirebasePromoConfig.adminEmail.toLowerCase()) {
      throw Exception('Bu akkaunt admin emas');
    }
    final j = await _api('GET', '/promos?pageSize=300');
    final docs = (j['documents'] as List?) ?? [];
    final list = docs.map((d) => _decDoc(d as Map<String, dynamic>)).toList();
    list.sort((a, b) => a.id.compareTo(b.id));
    return list;
  }

  /// Boshqa qurilma / qayta o'rnatishdan keyin oldingi kodlarni tiklash (`promo.js` `restore()`).
  Future<int> restoreRedemptions() async {
    await _ensureAuth();
    final res = await _net(http.post(
      Uri.parse('$_base:runQuery'),
      headers: {
        'Authorization': 'Bearer $_idToken',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'structuredQuery': {
          'from': [
            {'collectionId': 'redemptions'}
          ],
          'where': {
            'fieldFilter': {
              'field': {'fieldPath': 'uid'},
              'op': 'EQUAL',
              'value': {'stringValue': _uid},
            }
          },
          'limit': 500,
        }
      }),
    ));
    if (res.statusCode < 200 || res.statusCode >= 300) return 0;
    dynamic arr;
    try {
      arr = jsonDecode(res.body);
    } catch (caughtError, caughtStack) {
      AppLog.error(caughtError, caughtStack, 'promo_service');
      return 0;
    }
    if (arr is! List) return 0;
    var count = 0;
    for (final x in arr) {
      if (x is! Map || x['document'] is! Map) continue;
      final doc = x['document'] as Map<String, dynamic>;
      final fields = (doc['fields'] as Map<String, dynamic>?) ?? {};
      final map = fields.map((k, val) => MapEntry(k, _dec(val)));
      final id = (doc['name']?.toString() ?? '').split('/').last;
      final code = (map['code']?.toString() ?? id.split('_').first);
      final rwMap = (map['reward'] as Map<String, dynamic>?) ?? {};
      final rw = PromoReward(
        stars: (rwMap['stars'] as num?)?.toInt() ?? 0,
        items: ((rwMap['items'] as List?) ?? []).map((e) => e.toString()).toList(),
        msg: rwMap['msg']?.toString() ?? '',
      );
      if (await _applyReward(code, rw)) count++;
    }
    return count;
  }

  Future<void> savePromo({
    required String code,
    required bool isNew,
    required int stars,
    required List<String> items,
    required bool active,
    String? msg,
    int? maxUses,
    String? onlyEmail,
    DateTime? expiresAt,
  }) async {
    final normCode = _norm(code);
    if (!RegExp(r'^[A-Z0-9_-]{3,32}$').hasMatch(normCode)) {
      throw Exception('Kod 3–32 ta belgi: A–Z, 0–9, _ yoki -');
    }
    if (stars <= 0 && items.isEmpty) {
      throw Exception('Yulduz yoki narsa tanlang');
    }
    await _ensureAuth();
    final rw = <String, dynamic>{'stars': stars, 'items': items};
    if (msg != null && msg.trim().isNotEmpty) rw['msg'] = msg.trim();
    final fields = <String, dynamic>{
      'active': _enc(active),
      'reward': _enc(rw),
      'maxUses': maxUses != null ? _enc(maxUses) : _enc(null),
      'expiresAt': expiresAt != null ? _enc(expiresAt) : _enc(null),
      'onlyEmail': (onlyEmail != null && onlyEmail.trim().isNotEmpty) ? _enc(onlyEmail.trim().toLowerCase()) : _enc(null),
    };
    final path = '/promos/${Uri.encodeComponent(normCode)}';
    if (isNew) {
      fields['uses'] = _enc(0);
      await _api('PATCH', '$path?currentDocument.exists=false', {'fields': fields});
    } else {
      final mask = fields.keys.map((k) => 'updateMask.fieldPaths=$k').join('&');
      await _api('PATCH', '$path?$mask', {'fields': fields});
    }
  }

  Future<void> deletePromo(String code) async {
    await _api('DELETE', '/promos/${Uri.encodeComponent(code)}');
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
    ref.watch(driveSyncProvider.notifier),
    ref.watch(prefsStoreProvider),
    ref.watch(unifiedStoreProvider),
  );
});
