import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../../core/app_log.dart';
import '../../core/storage/prefs_store.dart';
import '../promo/promo_service.dart';

class DaloilSection {
  final String id;
  final String title;
  final String arabic;
  final String translation;
  final int order;
  final bool published;

  const DaloilSection({
    required this.id,
    required this.title,
    required this.arabic,
    required this.translation,
    required this.order,
    required this.published,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'arabic': arabic,
        'translation': translation,
        'order': order,
        'published': published,
      };

  factory DaloilSection.fromJson(Map<String, dynamic> j) => DaloilSection(
        id: j['id']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        arabic: j['arabic']?.toString() ?? '',
        translation: j['translation']?.toString() ?? '',
        order: (j['order'] as num?)?.toInt() ?? 0,
        published: j['published'] == true,
      );
}

class HadithItem {
  final String id;
  final String arabic;
  final String translation;
  final String source;
  final int order;
  final bool published;

  const HadithItem({
    required this.id,
    required this.arabic,
    required this.translation,
    required this.source,
    required this.order,
    required this.published,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'arabic': arabic,
        'translation': translation,
        'source': source,
        'order': order,
        'published': published,
      };

  factory HadithItem.fromJson(Map<String, dynamic> j) => HadithItem(
        id: j['id']?.toString() ?? '',
        arabic: j['arabic']?.toString() ?? '',
        translation: j['translation']?.toString() ?? '',
        source: j['source']?.toString() ?? '',
        order: (j['order'] as num?)?.toInt() ?? 0,
        published: j['published'] == true,
      );
}

/// Firestore REST orqali `daloil`, `hadiths` va `content_meta/version` ni keshlab o'qiydi.
/// Kesh kalitlari `g-` bilan boshlanadi — Drive va eksportga tushmaydi.
class ContentService {
  static const _daloilCacheKey = 'g-daloil-cache';
  static const _hadithsCacheKey = 'g-hadiths-cache';
  static const _metaCacheKey = 'g-content-meta';
  static const _timeout = Duration(seconds: 12);

  final PrefsStore _prefs;
  ContentService(this._prefs);

  String get _base =>
      'https://firestore.googleapis.com/v1/projects/${FirebasePromoConfig.projectId}/databases/(default)/documents';
  String get _keyParam => 'key=${Uri.encodeComponent(FirebasePromoConfig.apiKey)}';

  List<DaloilSection> getCachedDaloil() {
    final raw = _prefs.getString(_daloilCacheKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((e) => DaloilSection.fromJson(Map<String, dynamic>.from(e)))
          .where((e) => e.published)
          .toList()
        ..sort((a, b) => a.order.compareTo(b.order));
    } catch (e, st) {
      AppLog.error(e, st, 'content_service');
      return const [];
    }
  }

  List<HadithItem> getCachedHadiths() {
    final raw = _prefs.getString(_hadithsCacheKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((e) => HadithItem.fromJson(Map<String, dynamic>.from(e)))
          .where((e) => e.published)
          .toList()
        ..sort((a, b) => a.order.compareTo(b.order));
    } catch (e, st) {
      AppLog.error(e, st, 'content_service');
      return const [];
    }
  }

  Map<String, String> _cachedMeta() {
    final raw = _prefs.getString(_metaCacheKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final m = jsonDecode(raw) as Map;
      return m.map((k, v) => MapEntry('$k', '${v ?? ''}'));
    } catch (e, st) {
      AppLog.error(e, st, 'content_service');
      return {};
    }
  }

  Future<Map<String, String>> _fetchRemoteMeta() async {
    final res = await http
        .get(Uri.parse('$_base/content_meta/version?$_keyParam'))
        .timeout(_timeout);
    if (res.statusCode == 404) return {};
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Meta xatosi (${res.statusCode})');
    }
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    final fields = (j['fields'] as Map<String, dynamic>?) ?? {};
    String readTs(String k) {
      final v = fields[k];
      if (v is! Map) return '';
      return (v['timestampValue'] ?? v['stringValue'] ?? v['integerValue'] ?? '').toString();
    }

    return {
      'daloil': readTs('daloilUpdatedAt'),
      'hadiths': readTs('hadithsUpdatedAt'),
    };
  }

  /// `published == true` hujjatlarini `runQuery` + sahifalash (`offset` va `pageToken` fallback) bilan oladi.
  Future<List<Map<String, dynamic>>> _queryPublished(String collection) async {
    final all = <Map<String, dynamic>>[];
    const pageSize = 100;
    var offset = 0;

    while (true) {
      final res = await http
          .post(
            Uri.parse('$_base:runQuery?$_keyParam'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'structuredQuery': {
                'from': [
                  {'collectionId': collection}
                ],
                'where': {
                  'fieldFilter': {
                    'field': {'fieldPath': 'published'},
                    'op': 'EQUAL',
                    'value': {'booleanValue': true},
                  }
                },
                'limit': pageSize,
                if (offset > 0) 'offset': offset,
              }
            }),
          )
          .timeout(_timeout);

      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception('Yuklash xatosi (${res.statusCode})');
      }
      final arr = jsonDecode(res.body);
      if (arr is! List || arr.isEmpty) break;

      var pageCount = 0;
      for (final row in arr) {
        if (row is Map && row['document'] is Map) {
          all.add(Map<String, dynamic>.from(row['document'] as Map));
          pageCount++;
        }
      }
      if (pageCount < pageSize) break;
      offset += pageCount;
    }
    return all;
  }

  static dynamic _dec(dynamic v) {
    if (v is! Map) return null;
    if (v.containsKey('stringValue')) return v['stringValue'];
    if (v.containsKey('integerValue')) return int.tryParse(v['integerValue'].toString()) ?? 0;
    if (v.containsKey('doubleValue')) return double.tryParse(v['doubleValue'].toString()) ?? 0.0;
    if (v.containsKey('booleanValue')) return v['booleanValue'] == true;
    return null;
  }

  static Map<String, dynamic> _docMap(Map<String, dynamic> doc) {
    final fields = (doc['fields'] as Map?) ?? const {};
    final out = <String, dynamic>{
      'id': (doc['name']?.toString() ?? '').split('/').last,
    };
    for (final e in fields.entries) {
      out['${e.key}'] = _dec(e.value);
    }
    return out;
  }

  Future<List<DaloilSection>> syncDaloil({bool force = false}) async {
    final cached = getCachedDaloil();
    final meta = _cachedMeta();
    final remoteMeta = await _fetchRemoteMeta();
    final rVer = remoteMeta['daloil'] ?? '';
    final cVer = meta['daloil'] ?? '';

    if (!force && cached.isNotEmpty && rVer.isNotEmpty && rVer == cVer) {
      return cached;
    }

    final docs = await _queryPublished('daloil');
    final items = docs.map(_docMap).map(DaloilSection.fromJson).where((e) => e.published).toList()
      ..sort((a, b) => a.order.compareTo(b.order));

    await _prefs.setString(_daloilCacheKey, jsonEncode(items.map((e) => e.toJson()).toList()));
    if (rVer.isNotEmpty) {
      meta['daloil'] = rVer;
      await _prefs.setString(_metaCacheKey, jsonEncode(meta));
    }
    return items;
  }

  Future<List<HadithItem>> syncHadiths({bool force = false}) async {
    final cached = getCachedHadiths();
    final meta = _cachedMeta();
    final remoteMeta = await _fetchRemoteMeta();
    final rVer = remoteMeta['hadiths'] ?? '';
    final cVer = meta['hadiths'] ?? '';

    if (!force && cached.isNotEmpty && rVer.isNotEmpty && rVer == cVer) {
      return cached;
    }

    final docs = await _queryPublished('hadiths');
    final items = docs.map(_docMap).map(HadithItem.fromJson).where((e) => e.published).toList()
      ..sort((a, b) => a.order.compareTo(b.order));

    await _prefs.setString(_hadithsCacheKey, jsonEncode(items.map((e) => e.toJson()).toList()));
    if (rVer.isNotEmpty) {
      meta['hadiths'] = rVer;
      await _prefs.setString(_metaCacheKey, jsonEncode(meta));
    }
    return items;
  }

  /// Sahifalanuvchi `GET` so'rovlari uchun `pageToken` yordamchisi.
  Future<List<Map<String, dynamic>>> fetchPagedCollection(String path) async {
    final out = <Map<String, dynamic>>[];
    String? token;
    do {
      final q = token == null ? 'pageSize=100&$_keyParam' : 'pageSize=100&pageToken=${Uri.encodeComponent(token)}&$_keyParam';
      final res = await http.get(Uri.parse('$_base/$path?$q')).timeout(_timeout);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception('Sahifalash xatosi (${res.statusCode})');
      }
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      final docs = (j['documents'] as List?) ?? const [];
      for (final d in docs) {
        if (d is Map) out.add(Map<String, dynamic>.from(d));
      }
      token = j['nextPageToken']?.toString();
    } while (token != null && token.isNotEmpty);
    return out;
  }
}

final contentServiceProvider = Provider<ContentService>((ref) {
  return ContentService(ref.watch(prefsStoreProvider));
});
