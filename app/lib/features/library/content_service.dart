import '../../core/utils/json_read.dart';
import '../../core/models/keys.dart';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../../core/cloud/app_check.dart';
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

  Map<String, Object?> toJson() => {
        K.id: id,
        K.title: title,
        K.arabic: arabic,
        K.translation: translation,
        K.order: order,
        K.published: published,
      };

  factory DaloilSection.fromJson(Map<String, Object?> j) => DaloilSection(
        id: j[K.id]?.toString() ?? '',
        title: j[K.title]?.toString() ?? '',
        arabic: j[K.arabic]?.toString() ?? '',
        translation: j[K.translation]?.toString() ?? '',
        order: asNum(j[K.order])?.toInt() ?? 0,
        published: j[K.published] == true,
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

  Map<String, Object?> toJson() => {
        K.id: id,
        K.arabic: arabic,
        K.translation: translation,
        K.source: source,
        K.order: order,
        K.published: published,
      };

  factory HadithItem.fromJson(Map<String, Object?> j) => HadithItem(
        id: j[K.id]?.toString() ?? '',
        arabic: j[K.arabic]?.toString() ?? '',
        translation: j[K.translation]?.toString() ?? '',
        source: j[K.source]?.toString() ?? '',
        order: asNum(j[K.order])?.toInt() ?? 0,
        published: j[K.published] == true,
      );
}

/// Firestore REST orqali `daloil`, `hadiths` va `content_meta/version` ni keshlab o'qiydi.
/// Kesh kalitlari `g-` bilan boshlanadi — bulutga va eksportga tushmaydi.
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
          .map((e) => DaloilSection.fromJson(Map<String, Object?>.from(e)))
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
          .map((e) => HadithItem.fromJson(Map<String, Object?>.from(e)))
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
    final res = await http.get(Uri.parse('$_base/content_meta/version?$_keyParam'), headers: await appCheckHeaders(Uri.parse('$_base/content_meta/version?$_keyParam')))
        .timeout(_timeout);
    if (res.statusCode == 404) return {};
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Meta xatosi (${res.statusCode})');
    }
    final j = jsonDecode(res.body) as Map<String, Object?>;
    final fields = (j[K.fields] as Map<String, Object?>?) ?? {};
    String readTs(String k) {
      final v = fields[k];
      if (v is! Map) return '';
      return (v[K.timestampValue] ?? v[K.stringValue] ?? v[K.integerValue] ?? '').toString();
    }

    return {
      K.daloil: readTs('daloilUpdatedAt'),
      K.hadiths: readTs('hadithsUpdatedAt'),
    };
  }

  /// `published == true` hujjatlarini `runQuery` + sahifalash (`offset` va `pageToken` fallback) bilan oladi.
  Future<List<Map<String, Object?>>> _queryPublished(String collection) async {
    final all = <Map<String, Object?>>[];
    const pageSize = 100;
    var offset = 0;

    while (true) {
      final res = await http.post(
            Uri.parse('$_base:runQuery?$_keyParam'),
            headers: await appCheckHeaders(Uri.parse('$_base:runQuery?$_keyParam'), {K.ContentType: 'application/json'}),
            body: jsonEncode({
              K.structuredQuery: {
                K.from: [
                  {K.collectionId: collection}
                ],
                K.where: {
                  K.fieldFilter: {
                    K.field: {K.fieldPath: 'published'},
                    K.op: 'EQUAL',
                    K.value: {K.booleanValue: true},
                  }
                },
                K.limit: pageSize,
                if (offset > 0) K.offset: offset,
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
        if (row is Map && row[K.document] is Map) {
          all.add(Map<String, Object?>.from(row[K.document] as Map));
          pageCount++;
        }
      }
      if (pageCount < pageSize) break;
      offset += pageCount;
    }
    return all;
  }

  static Object? _dec(Object? v) {
    if (v is! Map) return null;
    if (v.containsKey('stringValue')) return v[K.stringValue];
    if (v.containsKey('integerValue')) return int.tryParse(v[K.integerValue].toString()) ?? 0;
    if (v.containsKey('doubleValue')) return double.tryParse(v[K.doubleValue].toString()) ?? 0.0;
    if (v.containsKey('booleanValue')) return v[K.booleanValue] == true;
    return null;
  }

  static Map<String, Object?> _docMap(Map<String, Object?> doc) {
    final fields = (doc[K.fields] as Map?) ?? const {};
    final out = <String, Object?>{
      K.id: (doc[K.name]?.toString() ?? '').split('/').last,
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
    final rVer = remoteMeta[K.daloil] ?? '';
    final cVer = meta[K.daloil] ?? '';

    if (!force && cached.isNotEmpty && rVer.isNotEmpty && rVer == cVer) {
      return cached;
    }

    final docs = await _queryPublished('daloil');
    final items = docs.map(_docMap).map(DaloilSection.fromJson).where((e) => e.published).toList()
      ..sort((a, b) => a.order.compareTo(b.order));

    await _prefs.setString(_daloilCacheKey, jsonEncode(items.map((e) => e.toJson()).toList()));
    if (rVer.isNotEmpty) {
      meta[K.daloil] = rVer;
      await _prefs.setString(_metaCacheKey, jsonEncode(meta));
    }
    return items;
  }

  Future<List<HadithItem>> syncHadiths({bool force = false}) async {
    final cached = getCachedHadiths();
    final meta = _cachedMeta();
    final remoteMeta = await _fetchRemoteMeta();
    final rVer = remoteMeta[K.hadiths] ?? '';
    final cVer = meta[K.hadiths] ?? '';

    if (!force && cached.isNotEmpty && rVer.isNotEmpty && rVer == cVer) {
      return cached;
    }

    final docs = await _queryPublished('hadiths');
    final items = docs.map(_docMap).map(HadithItem.fromJson).where((e) => e.published).toList()
      ..sort((a, b) => a.order.compareTo(b.order));

    await _prefs.setString(_hadithsCacheKey, jsonEncode(items.map((e) => e.toJson()).toList()));
    if (rVer.isNotEmpty) {
      meta[K.hadiths] = rVer;
      await _prefs.setString(_metaCacheKey, jsonEncode(meta));
    }
    return items;
  }

}

final contentServiceProvider = Provider<ContentService>((ref) {
  return ContentService(ref.watch(prefsStoreProvider));
});
