import '../models/keys.dart';
import '../user_error.dart';
import '../app_log.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../../features/assistive/assist_store.dart';
import '../../features/focus/focus_store.dart';
import '../../features/home/home_screen.dart';
import '../../features/notifications/notif_service.dart';
import '../../features/settings/profile_screen.dart';
import '../native_bridge/native_channel.dart';
import '../storage/prefs_store.dart';
import '../storage/unified_store.dart';
import 'extras_sync.dart';
import 'legacy_migrator.dart';
import 'record_codec.dart';
import 'sync_data_probe.dart';

/// JSON daraxtining chuqur nusxasi (`Map<String, Object?>` / `List<Object?>`).
Object? _copyJson(Object? v) {
  if (v is Map) return <String, Object?>{for (final e in v.entries) '${e.key}': _copyJson(e.value)};
  if (v is List) return <Object?>[for (final x in v) _copyJson(x)];
  return v;
}

class AccountSyncState {
  final bool busy;
  final String status;
  final String email;
  final String displayName;

  const AccountSyncState({
    this.busy = false,
    this.status = '',
    this.email = '',
    this.displayName = '',
  });

  bool get linked => email.isNotEmpty;

  AccountSyncState copyWith({
    bool? busy,
    String? status,
    String? email,
    String? displayName,
  }) {
    return AccountSyncState(
      busy: busy ?? this.busy,
      status: status ?? this.status,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
    );
  }
}

/// Google 2 daqiqa ichida javob qaytarmaganda.
class _GoogleNoReply implements Exception {
  const _GoogleNoReply();
  @override
  String toString() => 'Google javob bermadi';
}

/// Google akkaunt (kirish/chiqish) va lokal snapshot. Bulut sinxroni: CloudSyncService.
/// Drive API ishlatilmaydi.
class AccountSyncService extends StateNotifier<AccountSyncState> {
  static const _writeFlagKey = 'drive-write-enabled';

  final NativeChannel _native;
  final PrefsStore _prefs;
  final UnifiedStore _store;

  String? _token;
  DateTime? _tokenExpiry;

  /// Bulutdan tiklangandan keyin ekranlar ma'lumotni qayta o'qishi uchun.
  final void Function() _onRestored;
  late final ExtrasSync _extras = ExtrasSync(_native, _prefs, gSkip);

  AccountSyncService(this._native, this._prefs, this._store, this._onRestored)
      : super(AccountSyncState(
          email: _prefs.getString(PrefsKeys.gEmail) ?? '',
          displayName: _resolveName(_prefs),
        ));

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
      if (done.isCompleted || raw is! Map || raw[K.type] != 'gTok') return;
      if (raw[K.ok] == true) {
        final tok = raw[K.token]?.toString() ?? '';
        final exp = (raw[K.expiresSec] as num?)?.toInt() ?? 3000;
        if (tok.isNotEmpty) {
          _token = tok;
          _tokenExpiry = DateTime.now().add(Duration(seconds: exp));
          done.complete(tok);
        } else {
          done.completeError(Exception('Google token bo’sh qaytdi'));
        }
      } else {
        done.completeError(Exception(raw[K.err]?.toString() ?? 'Google kirish xatosi'));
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

  Future<String> _fetchEmail(String token) async {
    final res = await http
        .get(
          Uri.parse('https://www.googleapis.com/oauth2/v3/userinfo'),
          headers: {K.Authorization: 'Bearer $token'},
        )
        .timeout(
          const Duration(seconds: 20),
          onTimeout: () => throw Exception('Internet sekin yoki ulanish yo’q.'),
        );
    if (res.statusCode != 200) throw Exception('Email aniqlanmadi (${res.statusCode})');
    final j = jsonDecode(res.body) as Map<String, Object?>;
    final name = j[K.name]?.toString() ?? '';
    if (name.isNotEmpty) {
      await _prefs.setString(PrefsKeys.gName, name);
    } else {
      await _prefs.remove(PrefsKeys.gName);
    }
    return j[K.email]?.toString() ?? '';
  }

  static const _ownerKey = 'g-owner'; // `g-` prefiksi: bulutga yuborilmaydi

  /// Telefondagi ma'lumot [previous] akkauntiga tegishli bo'lsa va [next] ulanayotgan bo'lsa so'raladi.
  static bool needsSwitchConfirm(String previous, String next, Map<String, Object?> localPack) =>
      previous.isNotEmpty &&
      previous.toLowerCase() != next.toLowerCase() &&
      SyncDataProbe.hasUserData(localPack);

  /// Akkauntni o'chirish: avval [deleteRest] (bulut ma'lumoti), keyin uzish.
  /// Xato bo'lsa to'xtaydi va xato chaqiruvchiga qaytadi.
  Future<void> deleteAccountData(Future<void> Function() deleteRest) async {
    if (state.busy) throw Exception('Sinxronlash tugashini kutib, qayta urinib ko’ring.');
    state = state.copyWith(busy: true);
    try {
      await deleteRest();
      await signOut();
    } finally {
      if (mounted) state = state.copyWith(busy: false);
    }
  }

  /// Yozuvli sinxron uchun joriy snapshot.
  Future<Map<String, Object?>> exportPack() async {
    await _store.ensureLoaded();
    // JSON matnga aylantirib qaytarishdan bir necha barobar yengil nusxa.
    return _copyJson(await _gPack()) as Map<String, Object?>;
  }

  /// Firestore'dan kelgan o'zgarishni yozadi. Fokus taymeriga tegmaydi.
  /// [base] — o'zgarish hisoblangan paytdagi holat. Undan beri foydalanuvchi yozgan yoki
  /// tahrirlash oynasi ochiq bo'lsa `false`: keyingi siklda qayta hisoblanadi.
  Future<bool> applySynced(
    Map<String, Object?> pack,
    Set<String> prefKeys,
    Map<String, String> base,
  ) async {
    final backup = await LegacyMigrator.savePreReplaceBackup(await _gPack(), prefix: 'presync');
    if (backup == null) {
      throw const FileSystemException('Lokal zaxira yozilmadi');
    }
    final now = RecordCodec.project(await exportPack());
    final records = Map<String, String>.from(base)..remove(RecordCodec.zikrStampKey);
    if (_store.editing > 0 || RecordCodec.canonical(now) != RecordCodec.canonical(records)) {
      return false;
    }
    final x = pack[K.x] as Map;
    final prefs = x[K.prefs] as Map;
    // Tekshiruv va yozish orasida `await` yo'q: shu oraliqda bosish kirib qololmaydi.
    final stamp = base[RecordCodec.zikrStampKey];
    if (stamp != null && RecordCodec.zikrStamp(_prefs.raw) != stamp) return false;
    final zikrWrites = [
      for (final k in prefKeys)
        if (k.startsWith('zk-')) _prefs.setRaw(k, prefs[k]),
    ];
    await Future.wait(zikrWrites);
    await _store.replaceEnvelope(Map<String, Object?>.from(pack)..remove('x'));
    final extras = <String, Object?>{};
    for (final k in prefKeys) {
      if (k.startsWith('ext-')) {
        extras[k.substring(4)] = x[k.substring(4)];
      } else if (!k.startsWith('zk-')) {
        await _prefs.setRaw(k, prefs[k]);
      }
    }
    if (extras.isNotEmpty) await _extras.restore(extras);
    _onRestored();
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
        await _prefs.remove('g-bu');
        for (final k in [PrefsKeys.gCname, 'g-su', 'g-last', 'g-xh', PrefsKeys.gDirtyMeta]) {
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
    } catch (e, st) {
      AppLog.error(e, st, 'account_sync');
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
    _token = null;
    _tokenExpiry = null;
    await _native.gForget();
    await _prefs.remove('g-bu');
    for (final k in [PrefsKeys.gEmail, PrefsKeys.gName, PrefsKeys.gCname, 'g-su', 'g-last', 'g-xh', PrefsKeys.gDirtyMeta]) {
      await _prefs.remove(k);
    }
    state = const AccountSyncState(status: 'Akkaunt uzildi');
  }

  /// `gPack()` (block-01.js)
  Future<Map<String, Object?>> _gPack() async {
    final env = await _store.ensureLoaded();
    final ls = <String, Object?>{};
    for (final e in _store.ls.entries) {
      if (!gSkip(e.key)) ls[e.key] = _prefs.raw(e.key) ?? e.value;
    }
    final u = (env[K.u] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch;
    return {
      K.app: 'sanalar-va-vazifalar',
      K.v: 3,
      K.u: u,
      K.data: env[K.data],
      K.ls: ls,
      K.x: await _extras.snapshot(),
    };
  }
}

final accountSyncProvider = StateNotifierProvider<AccountSyncService, AccountSyncState>((ref) {
  return AccountSyncService(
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
