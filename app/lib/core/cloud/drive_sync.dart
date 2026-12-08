import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../native_bridge/native_channel.dart';
import '../storage/original_import.dart';
import '../storage/prefs_store.dart';
import '../storage/unified_store.dart';

class DriveConflictInfo {
  final String fileId;
  final Map<String, dynamic> remoteEnvelope;
  final String remoteModified;
  const DriveConflictInfo({
    required this.fileId,
    required this.remoteEnvelope,
    required this.remoteModified,
  });
}

class DriveSyncState {
  final bool busy;
  final String status;
  final String email;
  final String displayName;
  final bool writeEnabled;
  final DriveConflictInfo? conflict;

  const DriveSyncState({
    this.busy = false,
    this.status = '',
    this.email = '',
    this.displayName = '',
    this.writeEnabled = false,
    this.conflict,
  });

  bool get linked => email.isNotEmpty;

  DriveSyncState copyWith({
    bool? busy,
    String? status,
    String? email,
    String? displayName,
    bool? writeEnabled,
    DriveConflictInfo? conflict,
    bool clearConflict = false,
  }) {
    return DriveSyncState(
      busy: busy ?? this.busy,
      status: status ?? this.status,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      writeEnabled: writeEnabled ?? this.writeEnabled,
      conflict: clearConflict ? null : (conflict ?? this.conflict),
    );
  }
}

/// 1:1 Google Drive `appDataFolder` sinxroni (`block-01.js` + `block-06.js`).
/// Format: `tracker-sync.json` = `{app:'sanalar-va-vazifalar', v:3, u, data:S, ls}`.
/// Omborxona: `vault-<added>-<size>`, `description` = meta JSON, `appProperties.done = '1'`.
class DriveSyncService extends StateNotifier<DriveSyncState> {
  static const _api = 'https://www.googleapis.com/drive/v3/files';
  static const _upload = 'https://www.googleapis.com/upload/drive/v3/files';
  static const _syncFile = 'tracker-sync.json';
  static const _writeFlagKey = 'drive-write-enabled';

  final NativeChannel _native;
  final PrefsStore _prefs;
  final UnifiedStore _store;

  String? _token;
  DateTime? _tokenExpiry;
  Timer? _autoTimer;
  bool _vaultBusy = false;

  DriveSyncService(this._native, this._prefs, this._store)
      : super(DriveSyncState(
          email: _prefs.getString(PrefsKeys.gEmail) ?? '',
          displayName: _resolveName(_prefs),
          writeEnabled: _prefs.getBool(_writeFlagKey, defaultValue: false),
        )) {
    _store.onMutated = scheduleAutoSync;
  }

  static String _resolveName(PrefsStore prefs) {
    final c = prefs.getString(PrefsKeys.gCname) ?? '';
    if (c.isNotEmpty) return c;
    final n = prefs.getString(PrefsKeys.gName) ?? '';
    if (n.isNotEmpty) return n;
    final em = prefs.getString(PrefsKeys.gEmail) ?? '';
    if (em.isEmpty) return '';
    final p = em.split('@').first;
    return p.isEmpty ? '' : '${p[0].toUpperCase()}${p.substring(1)}';
  }

  bool get hasValidToken =>
      _token != null &&
      _token!.isNotEmpty &&
      _tokenExpiry != null &&
      DateTime.now().isBefore(_tokenExpiry!.subtract(const Duration(seconds: 60)));

  /// `gSkip(k)` (block-01.js + block-06.js) bilan 1:1
  static bool gSkip(String k) {
    if (k.startsWith('g-')) return true;
    if (RegExp(r'^(tracker-(auth|noauth|bio|lkfail|lastbackup|v1|ring|snz)|sanalar-gz|perm-gate|perm-intro|pg-step)$')
        .hasMatch(k)) {
      return true;
    }
    if (RegExp(r'^vault-(idx|gdel|del)$').hasMatch(k)) return true;
    if (k == _writeFlagKey || k == PrefsKeys.legacyMigrated) return true;
    return false;
  }

  Future<void> setWriteEnabled(bool enabled) async {
    await _prefs.setBool(_writeFlagKey, enabled);
    state = state.copyWith(writeEnabled: enabled);
  }

  Future<String> obtainToken({bool interactive = true, bool pickAccount = false}) async {
    if (!pickAccount && hasValidToken) return _token!;
    final done = Completer<String>();
    late StreamSubscription sub;
    sub = nativeEvents.listen((raw) {
      if (done.isCompleted || raw is! Map || raw['type'] != 'gTok') return;
      if (raw['ok'] == true) {
        final tok = raw['token']?.toString() ?? '';
        final exp = (raw['expiresSec'] as num?)?.toInt() ?? 3000;
        if (tok.isNotEmpty) {
          _token = tok;
          _tokenExpiry = DateTime.now().add(Duration(seconds: exp));
          done.complete(tok);
        } else {
          done.completeError(Exception('Google token bo’sh qaytdi'));
        }
      } else {
        done.completeError(Exception(raw['err']?.toString() ?? 'Google kirish xatosi'));
      }
    });

    try {
      if (pickAccount) {
        await _native.gPick();
      } else {
        await _native.gAuth(interactive);
      }
      return await done.future.timeout(const Duration(minutes: 2));
    } finally {
      await sub.cancel();
    }
  }

  Future<http.Response> _gf(String method, String url, {Map<String, String>? headers, Object? body}) async {
    Future<http.Response> send(String tok) {
      final h = <String, String>{...?headers, 'Authorization': 'Bearer $tok'};
      final uri = Uri.parse(url);
      final req = switch (method) {
        'GET' => http.get(uri, headers: h),
        'POST' => http.post(uri, headers: h, body: body),
        'PATCH' => http.patch(uri, headers: h, body: body),
        'DELETE' => http.delete(uri, headers: h),
        _ => throw UnsupportedError(method),
      };
      return req.timeout(
        const Duration(seconds: 90),
        onTimeout: () => throw Exception('Internet sekin yoki uzildi. Keyinroq qayta uriniladi.'),
      );
    }

    var tok = await obtainToken(interactive: false);
    var res = await send(tok);
    if (res.statusCode == 401) {
      _token = null;
      tok = await obtainToken(interactive: false);
      res = await send(tok);
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Google xatosi ${res.statusCode}: ${res.body}');
    }
    return res;
  }

  Future<String> _fetchEmail(String token) async {
    final res = await http
        .get(
          Uri.parse('https://www.googleapis.com/oauth2/v3/userinfo'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(
          const Duration(seconds: 20),
          onTimeout: () => throw Exception('Internet sekin yoki ulanish yo’q.'),
        );
    if (res.statusCode != 200) throw Exception('Email aniqlanmadi (${res.statusCode})');
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    final name = j['name']?.toString() ?? '';
    if (name.isNotEmpty) {
      await _prefs.setString(PrefsKeys.gName, name);
    } else {
      await _prefs.remove(PrefsKeys.gName);
    }
    return j['email']?.toString() ?? '';
  }

  Future<void> signIn({bool allowSwitch = false}) async {
    state = state.copyWith(busy: true, status: 'Google akkaunt tanlanmoqda…');
    try {
      final tok = await obtainToken(interactive: true, pickAccount: true);
      final em = await _fetchEmail(tok);
      if (em.isEmpty) throw Exception('Email aniqlanmadi');
      final prev = _prefs.getString(PrefsKeys.gEmail) ?? '';
      if (prev.isNotEmpty && prev != em && !allowSwitch) {
        _token = null;
        throw Exception('Bu boshqa akkaunt ($em). Avval hozirgisini uzing.');
      }
      if (prev != em) {
        for (final k in [PrefsKeys.gCname, 'g-su', 'g-last', PrefsKeys.gDriveMeta]) {
          await _prefs.remove(k);
        }
      }
      await _prefs.setString(PrefsKeys.gEmail, em);
      state = state.copyWith(
        busy: false,
        email: em,
        displayName: _resolveName(_prefs),
        status: 'Ulandi: $em',
      );
      await syncNow(interactive: false);
    } catch (e) {
      state = state.copyWith(busy: false, status: 'Xato: $e');
      rethrow;
    }
  }

  /// Boshqa Google akkauntga o'tish (akkaunt tanlash oynasi ochiladi).
  Future<void> switchAccount() => signIn(allowSwitch: true);

  Future<void> signOut() async {
    _autoTimer?.cancel();
    _token = null;
    _tokenExpiry = null;
    for (final k in [PrefsKeys.gEmail, PrefsKeys.gName, PrefsKeys.gCname, 'g-su', 'g-last', PrefsKeys.gDriveMeta]) {
      await _prefs.remove(k);
    }
    state = DriveSyncState(writeEnabled: state.writeEnabled, status: 'Akkaunt uzildi');
  }

  void scheduleAutoSync() {
    if (!state.linked || !_prefs.loadPrefs().gsync || !state.writeEnabled) return;
    _autoTimer?.cancel();
    _autoTimer = Timer(const Duration(seconds: 4), () {
      if (!state.busy) unawaited(syncNow(interactive: false));
    });
  }

  Future<Map<String, dynamic>?> _gFind() async {
    final url = '$_api?spaces=appDataFolder&fields=${Uri.encodeQueryComponent('files(id,modifiedTime)')}'
        '&q=${Uri.encodeQueryComponent("name='$_syncFile'")}';
    final j = jsonDecode(utf8.decode((await _gf('GET', url)).bodyBytes)) as Map<String, dynamic>;
    final files = (j['files'] as List?) ?? const [];
    return files.isEmpty ? null : files.first as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> _gGet(String id) async {
    final bytes = (await _gf('GET', '$_api/$id?alt=media')).bodyBytes;
    return parseBackup(bytes);
  }

  /// `gPack()` (block-01.js)
  Future<Map<String, dynamic>> _gPack() async {
    final env = await _store.ensureLoaded();
    final ls = <String, dynamic>{};
    for (final e in _store.ls.entries) {
      if (!gSkip(e.key)) ls[e.key] = e.value;
    }
    final u = (env['u'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch;
    return {
      'app': 'sanalar-va-vazifalar',
      'v': 3,
      'u': u,
      'data': env['data'],
      'ls': ls,
    };
  }

  Future<void> _backupRemoteBeforeWrite(Map<String, dynamic> remoteEnv) async {
    final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/orig/drive_backups');
    await dir.create(recursive: true);
    final file = File('${dir.path}/prewrite_${DateTime.now().millisecondsSinceEpoch}.json');
    await file.writeAsString(jsonEncode(remoteEnv), flush: true);
  }

  void _checkWriteSafety(Map<String, dynamic> localPack, Map<String, dynamic>? remoteEnv) {
    if (!state.writeEnabled) {
      throw Exception('Drive yozish himoyasi yoqilgan (avval tiklashni sinab ko’ring).');
    }
    final localTables = (localPack['data']?['tb']?['tables'] as List?) ?? const [];
    final remoteTables = (remoteEnv?['data']?['tb']?['tables'] as List?) ?? const [];
    if (remoteTables.isNotEmpty && localTables.isEmpty) {
      throw Exception('Xavfsizlik to’xtatishi: bo’sh jadval ro’yxati Drive nusxasini bosib ketishiga ruxsat yo’q.');
    }
    if (remoteTables.isNotEmpty) {
      final remRows = remoteTables.fold<int>(0, (s, t) => s + ((t['rows'] as List?)?.length ?? 0));
      final locRows = localTables.fold<int>(0, (s, t) => s + ((t['rows'] as List?)?.length ?? 0));
      if (remRows > 20 && locRows < (remRows * 0.5)) {
        throw Exception('Xavfsizlik to’xtatishi: qatorlar soni 50% dan ko’p kamaygan ($locRows < $remRows).');
      }
    }
  }

  Future<void> _gPut(String? id, Map<String, dynamic> pack, Map<String, dynamic>? existingRemote) async {
    _checkWriteSafety(pack, existingRemote);
    if (existingRemote != null) {
      await _backupRemoteBeforeWrite(existingRemote);
    }
    final meta = id == null ? {'name': _syncFile, 'parents': ['appDataFolder']} : <String, dynamic>{};
    final boundary = 'tb${DateTime.now().millisecondsSinceEpoch}';
    final body = '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '${jsonEncode(meta)}\r\n'
        '--$boundary\r\n'
        'Content-Type: application/json\r\n\r\n'
        '${jsonEncode(pack)}\r\n'
        '--$boundary--';
    final url = '$_upload${id != null ? '/$id' : ''}?uploadType=multipart';
    await _gf(
      id != null ? 'PATCH' : 'POST',
      url,
      headers: {'Content-Type': 'multipart/related; boundary=$boundary'},
      body: utf8.encode(body),
    );
    final pu = (pack['u'] as num).toInt();
    await _prefs.setString('g-su', '$pu');
    await _prefs.remove(PrefsKeys.gDriveMeta);
  }

  Future<void> syncNow({bool interactive = true}) async {
    if (state.busy) return;
    state = state.copyWith(busy: true, status: 'Sinxronlanmoqda…', clearConflict: true);
    try {
      await obtainToken(interactive: interactive);
      final f = await _gFind();
      final su = int.tryParse(_prefs.getString('g-su') ?? '') ?? 0;
      await _store.ensureLoaded();
      final lu = (_store.env['u'] as num?)?.toInt() ?? 0;
      if (f == null) {
        if (state.writeEnabled) {
          await _gPut(null, await _gPack(), null);
        } else {
          state = state.copyWith(busy: false, status: 'Drive’da tracker-sync.json topilmadi (yozish o’chiq)');
          return;
        }
      } else {
        final rem = await _gGet('${f['id']}');
        final ru = (rem['u'] as num?)?.toInt() ?? 0;
        final localData = _store.data;
        final localIsEmpty = ((localData['tb']?['tables'] as List?) ?? const []).isEmpty &&
            ((localData['tasks'] as List?) ?? const []).isEmpty &&
            ((localData['dates'] as List?) ?? const []).isEmpty;
        final dirty = _prefs.getString(PrefsKeys.gDriveMeta) == '1' || (su == 0 && !localIsEmpty);
        final rch = ru > su;
        if (rch && dirty && ru != lu && lu > 0 && !localIsEmpty) {
          state = state.copyWith(
            busy: false,
            status: 'Ziddiyat aniqlandi',
            conflict: DriveConflictInfo(
              fileId: '${f['id']}',
              remoteEnvelope: rem,
              remoteModified: '${f['modifiedTime'] ?? ''}',
            ),
          );
          return;
        }
        if (rch && ru != lu) {
          await _applyRemote(rem);
        } else if (dirty && state.writeEnabled) {
          await _gPut('${f['id']}', await _gPack(), rem);
        }
      }
      await _prefs.setString('g-last', '${DateTime.now().millisecondsSinceEpoch}');
      state = state.copyWith(
        busy: false,
        status: state.writeEnabled ? 'Sinxronlandi' : 'Tekshirildi (yozish himoyasi yoqilgan)',
      );
      unawaited(syncVault());
    } catch (e) {
      state = state.copyWith(busy: false, status: 'Xato: $e');
    }
  }

  Future<void> resolveKeepLocal() async {
    final c = state.conflict;
    if (c == null) return;
    state = state.copyWith(busy: true, clearConflict: true, status: 'Mahalliy nusxa yuklanmoqda…');
    try {
      await _gPut(c.fileId, await _gPack(), c.remoteEnvelope);
      state = state.copyWith(busy: false, status: 'Mahalliy nusxa saqlandi');
    } catch (e) {
      state = state.copyWith(busy: false, status: 'Xato: $e');
    }
  }

  Future<void> resolveKeepRemote() async {
    final c = state.conflict;
    if (c == null) return;
    state = state.copyWith(busy: true, clearConflict: true, status: 'Google nusxasi yuklanmoqda…');
    try {
      await _applyRemote(c.remoteEnvelope);
      state = state.copyWith(busy: false, status: 'Google nusxasi yuklandi');
    } catch (e) {
      state = state.copyWith(busy: false, status: 'Xato: $e');
    }
  }

  Future<void> _applyRemote(Map<String, dynamic> rem) async {
    await _store.replaceEnvelope(rem);
    final ru = (rem['u'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch;
    await _prefs.setString('g-su', '$ru');
    await _prefs.remove(PrefsKeys.gDriveMeta);
  }

  /// Omborxona ikki tomonlama sinxroni (`gvsync` in `block-06.js`).
  Future<String> syncVault({bool downloadOnly = false}) async {
    if (_vaultBusy || !hasValidToken) return 'Omborxona: kutilmoqda';
    _vaultBusy = true;
    try {
      final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/orig/vault');
      await dir.create(recursive: true);

      final rem = await _listVaultRemote();
      final done = <String, Map<String, dynamic>>{};
      final bad = <Map<String, dynamic>>[];
      for (final f in rem) {
        final name = '${f['name']}';
        final k = name.startsWith('vault-') ? name.substring(6) : name;
        if (f['appProperties']?['done'] == '1') {
          done[k] = f;
        } else {
          bad.add(f);
        }
      }

      // Local files
      final localMeta = <String, File>{};
      for (final entity in dir.listSync().whereType<File>()) {
        if (entity.path.endsWith('.meta')) {
          try {
            final m = jsonDecode(await entity.readAsString()) as Map<String, dynamic>;
            final k = '${m['added']}-${m['size']}';
            localMeta[k] = File(entity.path.substring(0, entity.path.length - 5));
          } catch (_) {}
        }
      }

      var downCount = 0;
      var upCount = 0;

      // Delete remote items marked in vault-gdel (only if writeEnabled & !downloadOnly)
      if (!downloadOnly && state.writeEnabled) {
        final gdelRaw = _prefs.getString('vault-gdel') ?? '[]';
        final gdel = (jsonDecode(gdelRaw) as List).map((e) => '$e').toList();
        for (final k in gdel) {
          if (done.containsKey(k)) {
            await _gf('DELETE', '$_api/${done[k]!['id']}');
            done.remove(k);
          }
        }
        await _prefs.setString('vault-gdel', '[]');
        for (final b in bad) {
          await _gf('DELETE', '$_api/${b['id']}');
        }
        for (final entry in localMeta.entries) {
          if (!done.containsKey(entry.key) && await entry.value.exists()) {
            await _gvUp(entry.key, entry.value);
            upCount++;
          }
        }
      }

      for (final entry in done.entries) {
        if (!localMeta.containsKey(entry.key)) {
          await _gvDown(entry.value, dir);
          downCount++;
        }
      }

      return 'Omborxona: $downCount yuklab olindi, $upCount yuklandi (jami masofaviy: ${done.length})';
    } catch (e) {
      return 'Omborxona xatosi: $e';
    } finally {
      _vaultBusy = false;
    }
  }

  Future<List<Map<String, dynamic>>> _listVaultRemote() async {
    final out = <Map<String, dynamic>>[];
    var page = '';
    do {
      final url = '$_api?spaces=appDataFolder&pageSize=1000'
          '&fields=${Uri.encodeQueryComponent('nextPageToken,files(id,name,size,description,appProperties)')}'
          '&q=${Uri.encodeQueryComponent("name contains 'vault-'")}'
          '${page.isEmpty ? '' : '&pageToken=$page'}';
      final j = jsonDecode(utf8.decode((await _gf('GET', url)).bodyBytes)) as Map<String, dynamic>;
      out.addAll((j['files'] as List? ?? const []).cast<Map<String, dynamic>>());
      page = '${j['nextPageToken'] ?? ''}';
    } while (page.isNotEmpty);
    return out;
  }

  Future<void> _gvDown(Map<String, dynamic> f, Directory dir) async {
    final name = '${f['name']}'.replaceAll(RegExp(r'[^A-Za-z0-9-]'), '_');
    final body = (await _gf('GET', '$_api/${f['id']}?alt=media')).bodyBytes;
    await File('${dir.path}/$name').writeAsBytes(body, flush: true);
    await File('${dir.path}/$name.meta').writeAsString('${f['description'] ?? ''}', flush: true);
  }

  Future<void> _gvUp(String key, File dataFile) async {
    final metaFile = File('${dataFile.path}.meta');
    final desc = await metaFile.exists() ? await metaFile.readAsString() : '{}';
    final bytes = await dataFile.readAsBytes();
    final meta = {'name': 'vault-$key', 'parents': ['appDataFolder'], 'description': desc};
    final boundary = 'vb${DateTime.now().millisecondsSinceEpoch}';
    final head = utf8.encode(
      '--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n${jsonEncode(meta)}\r\n'
      '--$boundary\r\nContent-Type: application/octet-stream\r\n\r\n',
    );
    final tail = utf8.encode('\r\n--$boundary--');
    final payload = <int>[...head, ...bytes, ...tail];
    final res = await _gf(
      'POST',
      '$_upload?uploadType=multipart&fields=id',
      headers: {'Content-Type': 'multipart/related; boundary=$boundary'},
      body: payload,
    );
    final fid = (jsonDecode(res.body) as Map)['id'];
    await _gf(
      'PATCH',
      '$_api/$fid',
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'appProperties': {'done': '1'}
      }),
    );
  }
}

final driveSyncProvider = StateNotifierProvider<DriveSyncService, DriveSyncState>((ref) {
  return DriveSyncService(
    ref.watch(nativeChannelProvider),
    ref.watch(prefsStoreProvider),
    ref.watch(unifiedStoreProvider),
  );
});
