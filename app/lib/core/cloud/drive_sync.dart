import '../user_error.dart';
import '../app_log.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../../features/assistive/assist_store.dart';
import '../../features/focus/focus_store.dart';
import '../../features/home/home_screen.dart';
import '../../features/notifications/notif_service.dart';
import '../../features/settings/profile_screen.dart';
import '../native_bridge/native_channel.dart';
import '../storage/original_import.dart';
import '../storage/prefs_store.dart';
import '../storage/unified_store.dart';
import 'extras_sync.dart';
import 'legacy_migrator.dart';
import 'record_codec.dart';
import 'sync_data_probe.dart';
import 'sync_merge.dart';

class DriveConflictInfo {
  final String fileId;
  final Map<String, dynamic> remoteEnvelope;
  final String remoteModified;

  /// Bo'sh bo'lmasa: telefondagi nusxa keskin kichraygan, yuborish uchun tasdiq kerak.
  final String shrinkReason;
  /// true: xavfli tomon Google nusxasi (uni olish telefondagini kamaytiradi).
  final bool incoming;
  /// true: birinchi bog'lashda ikkala tomonda ham ma'lumot bor (3-variantli tanlov).
  final bool firstLink;
  final String localSummary;
  final String remoteSummary;
  const DriveConflictInfo({
    this.shrinkReason = '',
    this.incoming = false,
    this.firstLink = false,
    this.localSummary = '',
    this.remoteSummary = '',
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
  final bool pending; // Drive'ga hali yuborilmagan o'zgarish bor
  final DriveConflictInfo? conflict;

  const DriveSyncState({
    this.busy = false,
    this.status = '',
    this.email = '',
    this.displayName = '',
    this.writeEnabled = false,
    this.pending = false,
    this.conflict,
  });

  bool get linked => email.isNotEmpty;

  DriveSyncState copyWith({
    bool? busy,
    String? status,
    String? email,
    String? displayName,
    bool? writeEnabled,
    bool? pending,
    DriveConflictInfo? conflict,
    bool clearConflict = false,
  }) {
    return DriveSyncState(
      busy: busy ?? this.busy,
      status: status ?? this.status,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      writeEnabled: writeEnabled ?? this.writeEnabled,
      pending: pending ?? this.pending,
      conflict: clearConflict ? null : (conflict ?? this.conflict),
    );
  }
}

/// 1:1 Google Drive `appDataFolder` sinxroni (`block-01.js` + `block-06.js`).
/// Format: `tracker-sync.json` = `{app:'sanalar-va-vazifalar', v:3, u, data:S, ls}`.
/// Google 2 daqiqa ichida javob qaytarmaganda.
class _GoogleNoReply implements Exception {
  const _GoogleNoReply();
  @override
  String toString() => 'Google javob bermadi';
}

/// Yuborish Drive'dagi ko'p ma'lumotni o'chirib yuboradigan holat.
class UnsafeWrite implements Exception {
  final String reason;
  const UnsafeWrite(this.reason);
  @override
  String toString() => reason;
}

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

  /// Drive'dan tiklangandan keyin ekranlar ma'lumotni qayta o'qishi uchun.
  final void Function() _onRestored;
  late final ExtrasSync _extras = ExtrasSync(_native, _prefs, gSkip);
  String? _markedExtras;

  DriveSyncService(this._native, this._prefs, this._store, this._onRestored)
      : super(DriveSyncState(
          email: _prefs.getString(PrefsKeys.gEmail) ?? '',
          displayName: _resolveName(_prefs),
          // Maksimal himoya: Drive'ga yozish sukut bo'yicha YOQILGAN (xavfsizlik tekshiruvlari qoladi)
          writeEnabled: true, // har doim yoniq
          pending: _prefs.getString(PrefsKeys.gDriveMeta) == '1' &&
              (_prefs.getString(PrefsKeys.gEmail) ?? '').isNotEmpty,
        )) {
    _store.onMutated = () {
      if (state.linked) state = state.copyWith(pending: true);
      scheduleAutoSync();
      unawaited(_queueBackground());
    };
    _prefs.onChanged = (key) {
      if (!gSkip(key)) _checkSoon();
    };
    _native.onSettingChanged = _checkSoon;
    // Har 10 soniyada o'zgarish tekshiriladi; yuborilmagani bor ekan qayta uriniladi (internet qaytganini ham ushlaydi)
    _pendingTimer = Timer.periodic(const Duration(seconds: 10), (_) => _kick(throttle: true));
    // Ilova ochilishi bilan ham darhol tekshiramiz
    Future.delayed(const Duration(seconds: 2), _kick);
  }

  Timer? _pendingTimer;
  Timer? _retryTimer;
  int _retryN = 0;
  Timer? _checkTimer;

  /// Sozlama, fokus yoki profil o'zgardi: kutmasdan tekshiramiz.
  void _checkSoon() {
    if (!mounted || !state.linked) return;
    _checkTimer?.cancel();
    _checkTimer = Timer(const Duration(milliseconds: 500), () {
      if (!mounted || !state.linked) return;
      if (state.busy) {
        _checkSoon();
      } else if (state.conflict == null) {
        unawaited(_markExtrasIfChanged());
      }
    });
  }

  /// Ilovadan chiqilayotganda kutib turgan o'zgarish darhol yuboriladi.
  void onAppPaused() {
    _autoTimer?.cancel();
    unawaited(_markExtrasIfChanged().then((_) => _queueBackground()).then((_) => _kick()));
  }

  bool _queuing = false;
  bool _queueAgain = false;

  /// Yuborilmagan holatni Android'ga topshiradi: ilova yopilsa ham internet chiqqanda yuboriladi.
  Future<void> _queueBackground() async {
    // Drive background outbox o'chirilgan.
    return;
    if (_queuing) {
      _queueAgain = true;
      return;
    }
    _queuing = true;
    try {
      do {
        _queueAgain = false;
        if (!mounted || _deleting || !state.linked || state.conflict != null) break;
        if (_prefs.getString(PrefsKeys.gDriveMeta) != '1') break;
        final pack = await _gPack();
        // Tiklangan (ehtimol eski) nusxa fonda Google'ga yozilmaydi.
        if (_prefs.getString(UnifiedStore.recoveredKey) == '1') break;
        final u = (pack['u'] as num).toInt();
        // Fonda yuborilgan nusxani keyin "boshqa qurilma yozgan" deb o'ylamaslik uchun.
        final mine = _backgroundStamps()..add(u);
        final recent = mine.skip(mine.length > 50 ? mine.length - 50 : 0).join(',');
        await _prefs.setString('g-bu', recent);
        await _native.bgSave(
          jsonEncode(pack),
          email: state.email,
          su: int.tryParse(_prefs.getString('g-su') ?? '') ?? 0,
          u: u,
          mine: recent,
        );
      } while (_queueAgain);
    } catch (caughtError, caughtStack) {
      AppLog.error(caughtError, caughtStack, 'drive_sync');
      // Fon navbati qo'shimcha himoya: xato bo'lsa oddiy sinxron ishlayveradi.
    } finally {
      _queuing = false;
    }
  }

  List<int> _backgroundStamps() =>
      (_prefs.getString('g-bu') ?? '').split(',').map(int.tryParse).whereType<int>().toList();

  /// Fokus, zikr, profil va sozlamalar `UnifiedStore` orqali o'tmaydi:
  /// oxirgi yuborilgan holat bilan solishtirib, o'zgargan bo'lsa belgilaymiz.
  Future<void> _markExtrasIfChanged() async {
    _lastExtrasCheck = DateTime.now();
    try {
      final fp = ExtrasSync.fingerprint(await _extras.snapshot());
      if (fp == _prefs.getString('g-xh')) return;
      if (fp == _markedExtras && _prefs.getString(PrefsKeys.gDriveMeta) == '1') return;
      _markedExtras = fp;
      await _store.touch();
    } catch (err, stack) { AppLog.error(err, stack); }
  }

  DateTime _lastExtrasCheck = DateTime.fromMillisecondsSinceEpoch(0);

  /// [throttle] — davriy taymer uchun: to'liq snapshot (sozlamalar + native holat + xesh)
  /// daqiqada bir martadan ko'p olinmaydi. Sozlama o'zgarganda `_checkSoon` baribir darhol tekshiradi.
  Future<void> _kick({bool throttle = false}) async {
    // Drive fon/tekshiruv o'chirilgan. Firestore CloudSyncService orqali ishlaydi.
    return;
    if (!mounted) return;
    if (!state.linked) return;
    if (state.busy || state.conflict != null) return;
    if (!throttle || DateTime.now().difference(_lastExtrasCheck) >= const Duration(seconds: 60)) {
      await _markExtrasIfChanged();
    }
    if (!mounted || state.busy) return;
    if (_prefs.getString(PrefsKeys.gDriveMeta) != '1') return;
    unawaited(syncNow(interactive: false));
  }

  /// Ilova oldinga qaytganda chaqiriladi.
  void onAppResumed() => _kick();

  void _refreshPending() {
    final p = state.linked && _prefs.getString(PrefsKeys.gDriveMeta) == '1';
    if (p != state.pending) state = state.copyWith(pending: p);
  }

  void _scheduleRetry() {
    if (!mounted || !state.linked || _prefs.getString(PrefsKeys.gDriveMeta) != '1') return;
    const waits = [5, 15, 30, 60, 120];
    final w = waits[_retryN < waits.length ? _retryN : waits.length - 1];
    _retryN++;
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration(seconds: w), _kick);
  }

  @override
  void dispose() {
    _pendingTimer?.cancel();
    _retryTimer?.cancel();
    _autoTimer?.cancel();
    _checkTimer?.cancel();
    _prefs.onChanged = null;
    _native.onSettingChanged = null;
    super.dispose();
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
    if (k == _writeFlagKey || k == PrefsKeys.legacyMigrated) return true;
    return false;
  }

  static String _errStatus(Object e) => userError(e);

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
      return await done.future.timeout(
        const Duration(minutes: 2),
        onTimeout: () => throw const _GoogleNoReply(),
      );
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

  static const _ownerKey = 'g-owner'; // `g-` prefiksi: bulutga yuborilmaydi

  /// Telefondagi ma'lumot [previous] akkauntiga tegishli bo'lsa va [next] ulanayotgan bo'lsa so'raladi.
  static bool needsSwitchConfirm(String previous, String next, Map<String, dynamic> localPack) =>
      previous.isNotEmpty &&
      previous.toLowerCase() != next.toLowerCase() &&
      SyncDataProbe.hasUserData(localPack);

  bool _deleting = false;

  /// Akkauntni o'chirish: avval Drive'dagi barcha ilova fayllari, keyin [deleteRest], keyin uzish.
  /// Biror qadam xato bersa to'xtaydi va xato chaqiruvchiga qaytadi.
  Future<void> deleteAccountData(Future<void> Function() deleteRest) async {
    if (state.busy) throw Exception('Sinxronlash tugashini kutib, qayta urinib ko’ring.');
    _deleting = true;
    _autoTimer?.cancel();
    _retryTimer?.cancel();
    state = state.copyWith(busy: true, clearConflict: true);
    try {
      await _native.bgCancel();
      await obtainToken(interactive: true);
      while (true) {
        final res = await _gf(
          'GET',
          'https://www.googleapis.com/drive/v3/files?spaces=appDataFolder&fields=files(id)&pageSize=100',
        );
        final files = (jsonDecode(res.body)['files'] as List?) ?? const [];
        if (files.isEmpty) break;
        for (final f in files) {
          await _gf('DELETE', 'https://www.googleapis.com/drive/v3/files/${f['id']}');
        }
      }
      await deleteRest();
      await signOut();
    } finally {
      _deleting = false;
      if (mounted) state = state.copyWith(busy: false);
    }
  }

  /// Yozuvli sinxron uchun joriy snapshot.
  Future<Map<String, dynamic>> exportPack() async {
    await _store.ensureLoaded();
    return jsonDecode(jsonEncode(await _gPack())) as Map<String, dynamic>;
  }

  /// Firestore'dan kelgan o'zgarishni yozadi. Fokus taymeriga tegmaydi.
  /// [base] — o'zgarish hisoblangan paytdagi holat. Undan beri foydalanuvchi yozgan yoki
  /// tahrirlash oynasi ochiq bo'lsa `false`: keyingi siklda qayta hisoblanadi.
  Future<bool> applySynced(
    Map<String, dynamic> pack,
    Set<String> prefKeys,
    Map<String, String> base,
  ) async {
    final backup = await LegacyMigrator.savePreReplaceBackup(await _gPack(), prefix: 'presync');
    if (backup == null) {
      throw const FileSystemException('Lokal zaxira yozilmadi');
    }
    final now = RecordCodec.project(await exportPack());
    if (_store.editing > 0 || RecordCodec.canonical(now) != RecordCodec.canonical(base)) {
      return false;
    }
    await _store.replaceEnvelope(Map<String, dynamic>.from(pack)..remove('x'));
    final x = pack['x'] as Map;
    final prefs = x['prefs'] as Map;
    final extras = <String, dynamic>{};
    for (final k in prefKeys) {
      if (k.startsWith('ext-')) {
        extras[k.substring(4)] = x[k.substring(4)];
      } else {
        await _prefs.setRaw(k, prefs[k]);
      }
    }
    if (extras.isNotEmpty) await _extras.restore(extras);
    _onRestored();
    await _store.touch(); // Drive zaxirasi ham yangilansin
    return true;
  }

  Future<void> signIn({
    bool allowSwitch = false,
    Future<bool> Function(String previous, String next)? confirmSwitch,
  }) async {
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
      final owner = prev.isNotEmpty ? prev : (_prefs.getString(_ownerKey) ?? '');
      if (needsSwitchConfirm(owner, em, await _gPack())) {
        final ok = confirmSwitch != null && await confirmSwitch(owner, em);
        if (!ok) {
          _token = null;
          if (prev.isNotEmpty) {
            await _native.gSetAcc(prev);
          } else {
            await _native.gForget();
          }
          state = state.copyWith(busy: false, status: 'Ulanish bekor qilindi');
          return;
        }
      }
      await _prefs.setString(_ownerKey, em);
      if (prev != em) {
        await _native.bgCancel();
        await _prefs.remove('g-bu');
        for (final k in [PrefsKeys.gCname, 'g-su', 'g-last', 'g-xh', PrefsKeys.gDriveMeta]) {
          await _prefs.remove(k);
        }
      }
      await _prefs.setString(PrefsKeys.gEmail, em);
      await _native.gSetAcc(em);
      state = state.copyWith(
        busy: false,
        email: em,
        displayName: _resolveName(_prefs),
        status: 'Ulandi: $em',
      );
      await syncNow(interactive: false);
    } catch (e, st) {
      AppLog.error(e, st, 'drive_sync');
      state = state.copyWith(busy: false, status: _errStatus(e));
      rethrow;
    }
  }

  /// Boshqa Google akkauntga o'tish (akkaunt tanlash oynasi ochiladi).
  Future<void> switchAccount({Future<bool> Function(String previous, String next)? confirmSwitch}) =>
      signIn(allowSwitch: true, confirmSwitch: confirmSwitch);

  Future<void> signOut() async {
    final email = _prefs.getString(PrefsKeys.gEmail) ?? '';
    if (email.isNotEmpty) await _prefs.setString(_ownerKey, email);
    _autoTimer?.cancel();
    _token = null;
    _tokenExpiry = null;
    await _native.bgCancel();
    await _native.gForget();
    await _prefs.remove('g-bu');
    for (final k in [PrefsKeys.gEmail, PrefsKeys.gName, PrefsKeys.gCname, 'g-su', 'g-last', 'g-xh', PrefsKeys.gDriveMeta]) {
      await _prefs.remove(k);
    }
    _retryTimer?.cancel();
    state = DriveSyncState(writeEnabled: state.writeEnabled, status: 'Akkaunt uzildi');
  }

  /// Drive avtomatik yozish o'chirilgan (Firestore asosiy sinxron).
  /// Bu metod endi hech narsa qilmaydi — moslik uchun saqlangan.
  void scheduleAutoSync() {
    // no-op: Drive write retired. CloudSyncService handles Firestore.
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
      if (!gSkip(e.key)) ls[e.key] = _prefs.raw(e.key) ?? e.value;
    }
    final u = (env['u'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch;
    return {
      'app': 'sanalar-va-vazifalar',
      'v': 3,
      'u': u,
      'data': env['data'],
      'ls': ls,
      'x': await _extras.snapshot(),
    };
  }

  Future<void> _backupRemoteBeforeWrite(Map<String, dynamic> remoteEnv) async {
    final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/orig/drive_backups');
    await dir.create(recursive: true);
    final file = File('${dir.path}/prewrite_${DateTime.now().millisecondsSinceEpoch}.json');
    await file.writeAsString(jsonEncode(remoteEnv), flush: true);
    // Joy cheklangan: faqat oxirgi 3 ta zaxira qoladi.
    final all = dir.listSync().whereType<File>().where((f) => f.path.contains('prewrite_')).toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    for (final oldFile in all.skip(3)) {
      try {
        await oldFile.delete();
      } catch (err, stack) { AppLog.error(err, stack); }
    }
  }

  /// Xavfli kichrayish sababi; xavf bo'lmasa `null`.
  /// Barcha manbalarni (tables, tasks, dates, timeline, focus, zikr, memos, profil) tekshiradi.
  static String? unsafeShrink(Map<String, dynamic> localPack, Map<String, dynamic>? remoteEnv) {
    final remoteHas = SyncDataProbe.hasUserData(remoteEnv);
    final localHas = SyncDataProbe.hasUserData(localPack);
    if (remoteHas && !localHas) {
      return 'Telefondagi nusxa bo’sh, Google’da esa ma’lumot bor.';
    }
    final localTables = (localPack['data']?['tb']?['tables'] as List?) ?? const [];
    final remoteTables = (remoteEnv?['data']?['tb']?['tables'] as List?) ?? const [];
    if (remoteTables.isEmpty) return null;
    if (localTables.isEmpty) return 'Telefonda birorta ham jadval qolmagan.';
    int rows(List tables) => tables.fold<int>(0, (s, t) => s + ((t['rows'] as List?)?.length ?? 0));
    final remRows = rows(remoteTables);
    final locRows = rows(localTables);
    if (remRows > 20 && locRows < (remRows * 0.5)) {
      return 'Jadval qatorlari $remRows tadan $locRows taga kamaygan.';
    }
    return null;
  }

  /// Google'dan olish telefondagi ko'p ma'lumotni o'chirib yuboradigan bo'lsa sababi.
  static String? unsafePull(Map<String, dynamic> localPack, Map<String, dynamic> remoteEnv) {
    if (unsafeShrink(remoteEnv, localPack) == null) return null;
    return 'Google’dagi nusxada ma’lumot telefondagidan keskin kam.';
  }

  /// [confirmed] — foydalanuvchi kichraygan nusxani yuborishni o'zi tasdiqlagan.
  Future<void> _gPut(String? id, Map<String, dynamic> pack, Map<String, dynamic>? existingRemote,
      {bool confirmed = false}) async {
    final risk = confirmed ? null : unsafeShrink(pack, existingRemote);
    if (risk != null) throw UnsafeWrite(risk);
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
    await _prefs.setString('g-xh', ExtrasSync.fingerprint(pack['x']));
    // Yuborish paytida yana o'zgargan bo'lsa, belgi qoladi va qayta yuboriladi.
    if ((_store.env['u'] as num?)?.toInt() == pu) {
      await _prefs.remove(PrefsKeys.gDriveMeta);
      await _native.bgCancel();
    } else {
      unawaited(_queueBackground()); // yangi g-su bilan
      scheduleAutoSync();
    }
  }

  Future<void> syncNow({bool interactive = true}) async {
    if (state.busy || _deleting) return;
    state = state.copyWith(busy: true, status: 'Sinxronlanmoqda…', clearConflict: true);
    try {
      await obtainToken(interactive: interactive);
      await _markExtrasIfChanged();
      final f = await _gFind();
      var su = int.tryParse(_prefs.getString('g-su') ?? '') ?? 0;
      await _store.ensureLoaded();
      final lu = (_store.env['u'] as num?)?.toInt() ?? 0;
      if (f == null) {
        await _gPut(null, await _gPack(), null);
      } else {
        final rem = await _gGet('${f['id']}');
        final ru = (rem['u'] as num?)?.toInt() ?? 0;
        // Drive'dagi nusxani shu telefon fonda yuborgan bo'lsa, bu ziddiyat emas.
        if (ru > su && _backgroundStamps().contains(ru)) {
          su = ru;
          await _prefs.setString('g-su', '$ru');
        }
        final localPack = await _gPack();
        final localSummary = SyncDataProbe.summarize(localPack);
        final remoteSummary = SyncDataProbe.summarize(rem);
        final localIsEmpty = !localSummary.hasAny;
        final remoteIsEmpty = !remoteSummary.hasAny;
        final dirty = _prefs.getString(PrefsKeys.gDriveMeta) == '1' || (su == 0 && !localIsEmpty);
        final rch = ru > su;
        if (_prefs.getString(UnifiedStore.recoveredKey) == '1') {
          await _native.bgCancel();
          // Firestore asosiy bo'lsa avval o'sha tiklaydi; aks holda foydalanuvchi tanlaydi.
          if (_prefs.getString('g-fs') == state.email.toLowerCase()) {
            state = state.copyWith(busy: false, status: 'Ma’lumot bulutdan tiklanmoqda');
            return;
          }
          state = state.copyWith(
            busy: false,
            status: 'Tasdiq kerak',
            conflict: DriveConflictInfo(
              fileId: '${f['id']}',
              remoteEnvelope: rem,
              remoteModified: '${f['modifiedTime'] ?? ''}',
              shrinkReason: 'Telefondagi saqlangan fayl o’qilmadi, eski nusxa ochildi.',
              incoming: true,
              localSummary: localSummary.describe(),
              remoteSummary: remoteSummary.describe(),
            ),
          );
          return;
        }
        // 1-bosqich tuzatish: birinchi bog'lashda ikkala tomonda ma'lumot bo'lsa HAR DOIM so'ra.
        // Firestore ishlayotgan bo'lsa Drive faqat zaxira: faqat yuboriladi.
        if (_prefs.getString('g-fs') == state.email.toLowerCase()) {
          if (dirty) await _gPut('${f['id']}', localPack, rem, confirmed: true);
          state = state.copyWith(busy: false, status: 'Zaxira yangilandi');
          _refreshPending();
          return;
        }
        if (su == 0 && !localIsEmpty && !remoteIsEmpty && ru != lu) {
          state = state.copyWith(
            busy: false,
            status: 'Ziddiyat aniqlandi',
            conflict: DriveConflictInfo(
              fileId: '${f['id']}',
              remoteEnvelope: rem,
              remoteModified: '${f['modifiedTime'] ?? ''}',
              firstLink: true,
              localSummary: localSummary.describe(),
              remoteSummary: remoteSummary.describe(),
            ),
          );
          return;
        }
        if (rch && dirty && ru != lu && lu > 0 && (su > 0 || !localIsEmpty)) {
          final shrink = unsafeShrink(localPack, rem) ?? '';
          state = state.copyWith(
            busy: false,
            status: 'Ziddiyat aniqlandi',
            conflict: DriveConflictInfo(
              fileId: '${f['id']}',
              remoteEnvelope: rem,
              remoteModified: '${f['modifiedTime'] ?? ''}',
              shrinkReason: shrink,
              localSummary: localSummary.describe(),
              remoteSummary: remoteSummary.describe(),
            ),
          );
          return;
        }
        if (rch && ru != lu) {
          final loss = unsafePull(localPack, rem);
          if (loss != null) {
            await _native.bgCancel();
            state = state.copyWith(
              busy: false,
              status: 'Tasdiq kerak: $loss',
              conflict: DriveConflictInfo(
                fileId: '${f['id']}',
                remoteEnvelope: rem,
                remoteModified: '${f['modifiedTime'] ?? ''}',
                shrinkReason: loss,
                incoming: true,
              ),
            );
            return;
          }
          // Tahrirlash oynasi ochiq: almashtirmaymiz, keyinroq qayta urinamiz.
          if (_store.editing > 0) {
            state = state.copyWith(busy: false, status: 'Tahrirlash tugagach sinxronlanadi');
            _scheduleRetry();
            return;
          }
          await _applyRemote(rem);
        } else if (dirty) {
          try {
            await _gPut('${f['id']}', await _gPack(), rem);
          } on UnsafeWrite catch (risk) {
            // Qayta-qayta urinmaymiz: qarorni foydalanuvchi qabul qiladi.
            await _native.bgCancel();
            state = state.copyWith(
              busy: false,
              status: 'Tasdiq kerak: ${risk.reason}',
              conflict: DriveConflictInfo(
                fileId: '${f['id']}',
                remoteEnvelope: rem,
                remoteModified: '${f['modifiedTime'] ?? ''}',
                shrinkReason: risk.reason,
              ),
            );
            return;
          }
        }
      }
      await _prefs.setString('g-last', '${DateTime.now().millisecondsSinceEpoch}');
      _retryN = 0;
      _refreshPending();
      state = state.copyWith(
        busy: false,
        status: 'Sinxronlandi',
      );
    } catch (e, st) {
      AppLog.error(e, st, 'drive_sync');
      state = state.copyWith(busy: false, status: _errStatus(e));
      _scheduleRetry();
    }
  }

  Future<void> resolveKeepLocal() async {
    final c = state.conflict;
    if (c == null) return;
    state = state.copyWith(busy: true, clearConflict: true, status: 'Mahalliy nusxa yuklanmoqda…');
    try {
      if (c.firstLink) await _prefs.setString('g-first', 'local');
      await _gPut(c.fileId, await _gPack(), c.remoteEnvelope, confirmed: true);
      _refreshPending();
      await _prefs.remove(UnifiedStore.recoveredKey);
      state = state.copyWith(busy: false, status: 'Mahalliy nusxa saqlandi');
    } catch (e) {
      // Xato bo'lsa savol saqlanadi: aks holda tasdiq yo'qolib qoladi.
      state = state.copyWith(busy: false, status: _errStatus(e), conflict: c);
    }
  }

  Future<void> resolveMerge() async {
    final c = state.conflict;
    if (c == null) return;
    state = state.copyWith(busy: true, clearConflict: true, status: 'Ma’lumotlar birlashtirilmoqda…');
    try {
      final localPack = await _gPack();
      final merged = SyncMerge.mergeEnvelopes(localPack, c.remoteEnvelope);
      await _applyRemote(merged);
      await _gPut(c.fileId, merged, c.remoteEnvelope, confirmed: true);
      _refreshPending();
      await _prefs.remove(UnifiedStore.recoveredKey);
      state = state.copyWith(busy: false, status: 'Ma’lumotlar birlashtirildi');
    } catch (e, st) {
      AppLog.error(e, st, 'drive_sync');
      state = state.copyWith(busy: false, status: _errStatus(e), conflict: c);
    }
  }

  Future<void> resolveKeepRemote() async {
    final c = state.conflict;
    if (c == null) return;
    state = state.copyWith(busy: true, clearConflict: true, status: 'Google nusxasi yuklanmoqda…');
    try {
      await _prefs.remove('g-first');
      await _applyRemote(c.remoteEnvelope);
      _refreshPending();
      await _prefs.remove(UnifiedStore.recoveredKey);
      state = state.copyWith(busy: false, status: 'Google nusxasi yuklandi');
    } catch (e, st) {
      AppLog.error(e, st, 'drive_sync');
      state = state.copyWith(busy: false, status: _errStatus(e));
    }
  }

  Future<void> _applyRemote(Map<String, dynamic> rem) async {
    // Zaxira yozilmasa almashtirmaymiz: ma'lumotni qaytarib bo'lmay qoladi.
    final backup = await LegacyMigrator.savePreReplaceBackup(await _gPack());
    if (backup == null) {
      throw const FileSystemException('Lokal zaxira yozilmadi');
    }
    final x = rem['x'];
    await _store.replaceEnvelope(Map<String, dynamic>.from(rem)..remove('x'));
    if (x is Map<String, dynamic>) {
      await _extras.restore(x);
      await _prefs.setString('g-xh', ExtrasSync.fingerprint(await _extras.snapshot()));
      _onRestored();
    } else {
      await _prefs.remove('g-xh'); // eski nusxa: qo'shimcha ma'lumot keyingi sinxronda yuboriladi
    }
    final ru = (rem['u'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch;
    await _prefs.setString('g-su', '$ru');
    await _prefs.remove(PrefsKeys.gDriveMeta);
    await _native.bgCancel();
  }
}

final driveSyncProvider = StateNotifierProvider<DriveSyncService, DriveSyncState>((ref) {
  return DriveSyncService(
    ref.watch(nativeChannelProvider),
    ref.watch(prefsStoreProvider),
    ref.watch(unifiedStoreProvider),
    () {
      ref.invalidate(prefsProvider);
      ref.invalidate(focusProvider);
      ref.invalidate(profileProvider);
      ref.invalidate(homeTimelineProvider);
      ref.read(homeTimelineProvider.notifier); // tiklangan jadval vidjetga ham yoziladi
      ref.read(assistProvider.notifier).pull();
      ref.read(notifServiceProvider).syncLivePrayerNotification();
    },
  );
});
