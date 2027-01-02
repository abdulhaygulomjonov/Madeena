import '../utils/perf.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../features/promo/promo_service.dart';
import '../app_log.dart';
import '../storage/prefs_store.dart';
import '../storage/unified_store.dart';
import '../user_error.dart';
import 'account_sync.dart';
import 'firestore_sync_client.dart';
import 'record_sync.dart';
import 'sync_data_probe.dart';
import 'sync_models.dart';
import 'sync_outbox.dart';

/// Auth token va UID provayderi (Firebase REST / fake test uchun).
typedef CloudAuthProvider = Future<({String uid, String idToken, String email})?> Function({
  bool interactive,
});

/// Offline-First + Cloud Sync asosiy boshqaruv xizmati.
///
/// - Lokal baza asosiy manba; har o'zgarish avval lokalga, keyin `outbox`ga yoziladi.
/// - Akkauntdan chiqish lokal ma'lumotlarni HECH QACHON o'chirmaydi.
/// - Boshqa akkaunt ulansa, ma'lumotlar aralashmaydi: `accountMismatch` ogohlantirishi beriladi.
/// - Akkauntni o'chirish bulutdagi `users/{uid}/...` hujjatlarini to'liq o'chiradi.
class CloudSyncService extends StateNotifier<SyncStatusState> {
  static const String _lastEmailKey = 'sync-last-email';
  static const String _lastUidKey = 'sync-last-uid';
  static const String _lastSyncKey = 'sync-last-at';

  final PrefsStore _prefs;
  final SyncOutbox _outbox;
  final CloudSyncTransport _transport;
  final CloudAuthProvider _authProvider;

  Timer? _retryTimer;
  Timer? _cycleTimer;
  Timer? _startTimer;
  Timer? _mutationTimer;
  Timer? _connectivityTimer;
  bool _probingConnectivity = false;
  bool _flushing = false;
  bool _syncing = false;
  bool _syncAgain = false;

  /// Lokal snapshotni o'qish/yozish. Testda `null` bo'lsa faqat navbat ishlaydi.
  PackReader? readPack;
  PackWriter? writePack;

  /// Google akkaunt amali band bo'lsa `true`.
  bool Function()? blocked;

  late final RecordSync _records =
      RecordSync(outbox: _outbox, storage: FileOutboxStorage.strict('sync_shadow.json'));

  CloudSyncService({
    required PrefsStore prefs,
    required SyncOutbox outbox,
    required CloudSyncTransport transport,
    required CloudAuthProvider authProvider,
  })  : _prefs = prefs,
        _outbox = outbox,
        _transport = transport,
        _authProvider = authProvider,
        super(SyncStatusState(
          linked: (prefs.getString(PrefsKeys.gEmail) ?? '').isNotEmpty,
          email: prefs.getString(PrefsKeys.gEmail) ?? '',
          uid: prefs.getString(_lastUidKey) ?? '',
          lastSyncAtMs: int.tryParse(prefs.getString(_lastSyncKey) ?? '') ?? 0,
          phase: (prefs.getString(PrefsKeys.gEmail) ?? '').isNotEmpty
              ? SyncPhase.synced
              : SyncPhase.guest,
        )) {
    unawaited(_init().catchError((Object e, StackTrace st) { AppLog.error(e, st, 'cloud_sync.init'); }));
  }

  Future<void> _init() async {
    try {
      await _outbox.ensureLoaded();
    } catch (err, st) {
      AppLog.error(err, st, 'cloud_sync'); // disk/plugin yo'q: keyingi siklda qayta uriniladi
    }
    if (!mounted) return;
    _refreshPhase();
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _cycleTimer?.cancel();
    _startTimer?.cancel();
    _mutationTimer?.cancel();
    _connectivityTimer?.cancel();
    super.dispose();
  }

  void _refreshPhase({SyncPhase? override, String? error}) {
    if (!mounted) return;
    if (!state.linked) {
      state = state.copyWith(
        phase: SyncPhase.guest,
        pendingOps: _outbox.length,
        lastError: '',
      );
      return;
    }
    final nextPhase = override ??
        (!state.online
            ? SyncPhase.offline
            : (_outbox.length > 0 ? SyncPhase.syncing : SyncPhase.synced));
    state = state.copyWith(
      phase: nextPhase,
      pendingOps: _outbox.length,
      lastError: error ?? (nextPhase == SyncPhase.error ? state.lastError : ''),
    );
  }

  /// Davriy sinxronni yoqadi (ilova ochiq paytda).
  void start() {
    _startCycleTimer('cloud_sync.cycle');
    _startTimer?.cancel();
    _startTimer = Timer(const Duration(seconds: 8), () => unawaited(syncAll().catchError((Object e, StackTrace st) { AppLog.error(e, st, 'cloud_sync.start'); })));
    _startProbe();
  }

  void _startProbe() {
    _connectivityTimer?.cancel();
    _connectivityTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      unawaited(_probeConnectivity().catchError((Object e, StackTrace st) { AppLog.error(e, st, 'cloud_sync.probe_tick'); }));
    });
    unawaited(_probeConnectivity().catchError((Object e, StackTrace st) { AppLog.error(e, st, 'cloud_sync.probe_init'); }));
  }

  /// Ilova fonda: tarmoqni tekshirish to'xtaydi (batareya tejaladi).
  void pauseProbe() {
    _connectivityTimer?.cancel();
    _cycleTimer?.cancel();
  }

  void resumeProbe() {
    if (_cycleTimer == null) return;
    _startCycleTimer('cloud_sync.resume_cycle');
    _startProbe();
  }

  /// Android tarmoq holati API'sidan mustaqil, haqiqiy internet endpointiga
  /// TCP ulanish bilan tekshiradi. Internet qaytishi 60 soniyadan kechikmay aniqlanadi.
  Future<void> _probeConnectivity() async {
    if (!mounted || !state.linked || _probingConnectivity) return;
    _probingConnectivity = true;
    Socket? socket;
    try {
      socket = await Socket.connect(
        'firestore.googleapis.com',
        443,
        timeout: const Duration(seconds: 4),
      );
      if (!state.online) await onConnectivityChanged(true);
    } catch (e, st) {
      AppLog.error(e, st, 'cloud_sync.probe');
      if (state.online) await onConnectivityChanged(false);
    } finally {
      socket?.destroy();
      _probingConnectivity = false;
    }
  }

  /// Lokal commit tugagach qisqa debounce bilan to'liq sinxronni boshlaydi.
  void onLocalMutation() {
    _mutationTimer?.cancel();
    _mutationTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted || !state.linked) return;
      unawaited(syncAll().catchError((Object e, StackTrace st) { AppLog.error(e, st, 'cloud_sync.syncAll'); }));
    });
  }

  /// To'liq sikl: yuborish va olish.
  Future<void> syncAll({bool interactive = false}) => Perf.op('syncAll', () => _syncAll(interactive: interactive));

  Future<void> _syncAll({bool interactive = false}) async {
    final read = readPack;
    final write = writePack;
    if (!mounted || read == null || write == null) return;
    if (_syncing) {
      _syncAgain = true;
      return;
    }
    final email = _prefs.getString(PrefsKeys.gEmail) ?? '';
    if (email.isEmpty) {
      state = state.copyWith(linked: false);
      _refreshPhase();
      return;
    }
    if (blocked?.call() ?? false) return;
    _syncing = true;
    state = state.copyWith(linked: true, online: true, email: email);
    _refreshPhase(override: SyncPhase.syncing);
    try {
      final auth = await _authProvider(interactive: interactive);
      if (auth == null) {
        _refreshPhase(override: SyncPhase.error, error: 'Google hisobiga qayta kiring.');
        return;
      }
      await read(); // baza yuklansin: tiklangan bo'lsa belgi shu yerda qo'yiladi
      final recovered = _prefs.getString(UnifiedStore.recoveredKey) == '1';
      final done = await _records.run(
        uid: auth.uid,
        fetch: (col, since) => _transport.fetchCollection(auth.uid, auth.idToken, col, sinceIso: since),
        flush: () => flushNow(interactive: interactive),
        read: read,
        write: write,
        preferLocal: _prefs.getString('g-first') == 'local',
        recovered: recovered,
      );
      if (_records.saved) {
        await _prefs.remove('g-first');
        if (recovered) await _prefs.remove(UnifiedStore.recoveredKey);
      }
      if (!mounted) return;
      if (_records.skipped > 0) {
        _refreshPhase(
          override: SyncPhase.error,
          error: '${_records.skipped} ta juda katta yozuv bulutga sig’madi.',
        );
        return;
      }
      if (!done) {
        if (state.phase == SyncPhase.syncing) {
          _refreshPhase(override: _outbox.isEmpty ? SyncPhase.synced : SyncPhase.error);
        }
        return;
      }
      await _prefs.setString('g-fs', email.toLowerCase());
      final ts = DateTime.now().millisecondsSinceEpoch;
      await _prefs.setString(_lastSyncKey, '$ts');
      state = state.copyWith(lastSyncAtMs: ts);
      _refreshPhase(override: SyncPhase.synced);
    } catch (err, st) {
      AppLog.error(err, st, 'cloud_sync');
      final offline = _isOffline(err);
      if (mounted) {
        if (offline) state = state.copyWith(online: false);
        _refreshPhase(override: offline ? SyncPhase.offline : SyncPhase.error, error: userError(err));
      }
    } finally {
      _syncing = false;
      if (_syncAgain && mounted) {
        _syncAgain = false;
        // Joriy sikl yakunlangach bitta qo'shimcha sikl: ko'p mutation bitta bo'ladi.
        _mutationTimer?.cancel();
        _mutationTimer = Timer(const Duration(milliseconds: 250), () {
          if (mounted) unawaited(syncAll().catchError((Object e, StackTrace st) { AppLog.error(e, st, 'cloud_sync.syncAll'); }));
        });
      }
    }
  }

  static bool _isOffline(Object err) =>
      err is SocketException || err is TimeoutException || err is http.ClientException;

  static bool _isRecordError(Object err) =>
      err is FormatException || (err is CloudWriteException && err.isRecordError);

  /// Aloqa yo'q: qolgan yozuvlarni kutib o'tirmaymiz.
  void _stopOffline(Object err) {
    state = state.copyWith(online: false);
    _refreshPhase(override: SyncPhase.offline, error: userError(err));
    _scheduleRetryTimer();
  }

  /// Akkaunt o'zgarganini tekshiradi: boshqa email bo'lsa `accountMismatch` qo'yadi.
  Future<bool> checkAccountSwitch(String nextEmail, Map<String, Object?> localPack) async {
    final prevEmail = (_prefs.getString(_lastEmailKey) ?? _prefs.getString(PrefsKeys.gEmail) ?? '').trim();
    if (prevEmail.isNotEmpty &&
        prevEmail.toLowerCase() != nextEmail.trim().toLowerCase() &&
        SyncDataProbe.hasUserData(localPack)) {
      state = state.copyWith(
        accountMismatch: AccountMismatchInfo(
          previousEmail: prevEmail,
          nextEmail: nextEmail,
          localSummary: SyncDataProbe.summarize(localPack),
        ),
      );
      return false;
    }
    state = state.copyWith(clearMismatch: true);
    return true;
  }

  /// Yangi o'zgarishni avval lokal bazaga yozilgandan keyin navbatga qo'shadi.
  Future<void> enqueueMutation({
    required String collection,
    required String docId,
    required OutboxOpType type,
    required Map<String, Object?> payload,
    String? opId,
  }) async {
    await _outbox.enqueue(
      collection: collection,
      docId: docId,
      type: type,
      payload: payload,
      opId: opId,
    );
    if (!state.linked) return;
    _refreshPhase(override: state.online ? SyncPhase.syncing : SyncPhase.offline);
    if (state.online) {
      unawaited(flushNow(interactive: false).catchError((Object e, StackTrace st) { AppLog.error(e, st, 'cloud_sync.flushNow'); }));
    }
  }

  /// Internet qaytganini yoki ilova oldinga chiqqanini bildiradi.
  Future<void> onConnectivityChanged(bool online) async {
    state = state.copyWith(online: online);
    if (!online) {
      _refreshPhase(override: SyncPhase.offline);
      return;
    }
    await _outbox.resetBackoffs();
    if (!state.linked) return;
    // Snapshot o'quvchisi ulanmagan bo'lsa ham navbat yuborilishi shart.
    if (readPack == null || writePack == null) {
      await flushNow();
    } else {
      await syncAll(interactive: false);
    }
  }

  /// Outbox'dagi tayyor operatsiyalarni Firestore'ga paketlab yuboradi.
  Future<void> flushNow({bool interactive = false, int? nowMs}) async {
    if (_flushing || !state.linked) return;
    await _outbox.ensureLoaded();
    if (_outbox.isEmpty) {
      _refreshPhase(override: SyncPhase.synced);
      return;
    }
    if (!state.online) {
      _refreshPhase(override: SyncPhase.offline);
      return;
    }

    final ready = _outbox.readyOps(nowMs: nowMs);
    if (ready.isEmpty) {
      _scheduleRetryTimer();
      return;
    }

    _flushing = true;
    _refreshPhase(override: SyncPhase.syncing);

    try {
      final auth = await _authProvider(interactive: interactive);
      if (auth == null) {
        _refreshPhase(override: SyncPhase.error, error: 'Google hisobiga qayta kiring.');
        return;
      }
      await _prefs.setString(_lastUidKey, auth.uid);
      await _prefs.setString(_lastEmailKey, auth.email);
      state = state.copyWith(uid: auth.uid, email: auth.email, linked: true);

      var failed = '';
      for (final batch in FirestoreSyncClient.batches(ready)) {
        try {
          await _transport.applyOps(auth.uid, auth.idToken, batch);
          await _outbox.markDoneAll([for (final op in batch) op.opId]);
          _refreshPhase(override: _outbox.isEmpty ? SyncPhase.synced : SyncPhase.syncing);
          continue;
        } catch (err, st) {
          AppLog.error(err, st, 'cloud_sync');
          if (!_isRecordError(err) || batch.length == 1) {
            await _outbox.markFailedAll([for (final op in batch) op.opId], nowMs: nowMs);
            if (_isOffline(err)) {
              _stopOffline(err);
              return;
            }
            failed = userError(err);
            if (_isRecordError(err)) continue; // qolgan paketlar yuborilaveradi
            break; // kvota yoki server xatosi: qayta-qayta urinib o'tirmaymiz
          }
        }
        // Paket atomar: bitta yaroqsiz yozuv hammasini to'xtatmasin, alohida yuboramiz.
        for (final op in batch) {
          try {
            await _transport.applyOp(auth.uid, auth.idToken, op);
            await _outbox.markDone(op.opId);
            _refreshPhase(override: _outbox.isEmpty ? SyncPhase.synced : SyncPhase.syncing);
          } catch (err, st) {
            AppLog.error(err, st, 'cloud_sync');
            await _outbox.markFailed(op.opId, nowMs: nowMs);
            if (_isOffline(err)) {
              _stopOffline(err);
              return;
            }
            failed = userError(err);
          }
        }
      }
      if (failed.isNotEmpty) {
        _refreshPhase(override: SyncPhase.error, error: failed);
        _scheduleRetryTimer();
        return;
      }

      final ts = DateTime.now().millisecondsSinceEpoch;
      await _prefs.setString(_lastSyncKey, '$ts');
      state = state.copyWith(lastSyncAtMs: ts);
      _refreshPhase(override: _outbox.isEmpty ? SyncPhase.synced : SyncPhase.syncing);
    } on SocketException catch (err, st) {
      AppLog.error(err, st, 'cloud_sync');
      state = state.copyWith(online: false);
      _refreshPhase(override: SyncPhase.offline, error: userError(err));
      _scheduleRetryTimer();
    } catch (err, st) {
      AppLog.error(err, st, 'cloud_sync');
      _refreshPhase(override: SyncPhase.error, error: userError(err));
      _scheduleRetryTimer();
    } finally {
      _flushing = false;
    }
  }

  /// Akkauntga ulanganini belgilash (birinchi bog'lashda outbox avtomatik yuboriladi).
  Future<void> markLinked({required String email, String uid = ''}) async {
    await _prefs.setString(_lastEmailKey, email);
    if (uid.isNotEmpty) await _prefs.setString(_lastUidKey, uid);
    state = state.copyWith(
      linked: true,
      email: email,
      uid: uid.isNotEmpty ? uid : state.uid,
      clearMismatch: true,
    );
    _refreshPhase();
  }

  /// Akkauntdan chiqish: lokal ma'lumotlar va outbox SAQLANADI, faqat bulut ulanishi uziladi.
  Future<void> onSignOut() async {
    _retryTimer?.cancel();
    state = SyncStatusState(
      phase: SyncPhase.guest,
      pendingOps: _outbox.length,
      online: state.online,
      linked: false,
    );
  }

  /// Akkauntni o'chirganda bulutdagi `users/{uid}/...` ostidagi HAMMA ma'lumotni o'chiradi.
  Future<int> deleteAllCloudData() async {
    final auth = await _authProvider(interactive: true);
    if (auth == null) {
      throw Exception('Google hisobiga qayta kiring.');
    }
    final deleted = await _transport.deleteAllUserDocs(
      auth.uid,
      auth.idToken,
      FirestoreSyncClient.userCollections,
    );
    await _outbox.clearAll();
    await _prefs.remove(_lastUidKey);
    await _prefs.remove(_lastEmailKey);
    await _prefs.remove(_lastSyncKey);
    await _prefs.remove('sync-migrated-v1');
    await _prefs.remove('g-fs');
    if (readPack != null) await _records.reset();
    state = const SyncStatusState(phase: SyncPhase.guest, linked: false);
    return deleted;
  }

  void _startCycleTimer(String tag) {
    _cycleTimer?.cancel();
    _cycleTimer = Timer.periodic(
      const Duration(minutes: 15),
      (_) => unawaited(syncAll().catchError((Object e, StackTrace st) { AppLog.error(e, st, tag); })),
    );
  }

  void _scheduleRetryTimer() {
    _retryTimer?.cancel();
    if (!mounted || !state.linked || _outbox.isEmpty) return;
    _retryTimer = Timer(const Duration(seconds: 15), () {
      if (mounted && state.linked && state.online) {
        unawaited(flushNow(interactive: false).catchError((Object e, StackTrace st) { AppLog.error(e, st, 'cloud_sync.flushNow'); }));
      }
    });
  }
}

final syncOutboxProvider = Provider<SyncOutbox>((ref) => SyncOutbox());

final cloudSyncProvider = StateNotifierProvider<CloudSyncService, SyncStatusState>((ref) {
  final prefs = ref.watch(prefsStoreProvider);
  final outbox = ref.watch(syncOutboxProvider);
  final service = CloudSyncService(
    prefs: prefs,
    outbox: outbox,
    transport: FirestoreSyncClient(),
    authProvider: ({bool interactive = false}) async {
      return ref.read(promoServiceProvider).ensureSession(interactive: interactive);
    },
  );
  ref.read(unifiedStoreProvider).onMutated = service.onLocalMutation;
  prefs.onChanged = (key) {
    // Local app metadata is not cloud data. All user-facing preference keys
    // (including zikr pending counters) schedule the same debounced sync.
    if (key != 'db-test' &&
        !key.startsWith('g-') &&
        !key.startsWith('sync-') &&
        !key.startsWith('tracker-') &&
        !key.startsWith('zk-') &&
        !key.startsWith('perm-') &&
        !key.startsWith('pg-')) {
      service.onLocalMutation();
    }
  };
  service
    ..readPack = (() => ref.read(accountSyncProvider.notifier).exportPack())
    ..writePack = ((pack, keys, base) => ref.read(accountSyncProvider.notifier).applySynced(pack, keys, base))
    ..blocked = () {
      final d = ref.read(accountSyncProvider);
      return d.busy;
    };
  // Kirish/chiqish holat belgisida darhol ko'rinsin.
  ref.listen<String>(accountSyncProvider.select((d) => d.email), (_, email) {
    if (email.isEmpty) {
      unawaited(service.onSignOut().catchError((Object e, StackTrace st) { AppLog.error(e, st, 'cloud_sync.signOut'); }));
    } else {
      unawaited(service.markLinked(email: email).then((_) => service.syncAll()).catchError((Object e, StackTrace st) { AppLog.error(e, st, 'cloud_sync.markLinked'); }));
    }
  });
  return service;
});
