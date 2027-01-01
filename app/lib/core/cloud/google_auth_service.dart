import '../models/keys.dart';
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_log.dart';
import '../native_bridge/native_channel.dart';
import '../storage/prefs_store.dart';
import '../user_error.dart';

/// Google kirish holati.
class GoogleAuthState {
  final bool busy;
  final String email;
  final String displayName;
  final String status;

  const GoogleAuthState({
    this.busy = false,
    this.email = '',
    this.displayName = '',
    this.status = '',
  });

  bool get linked => email.isNotEmpty;

  GoogleAuthState copyWith({
    bool? busy,
    String? email,
    String? displayName,
    String? status,
  }) {
    return GoogleAuthState(
      busy: busy ?? this.busy,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      status: status ?? this.status,
    );
  }
}

/// Google autentifikatsiya yordamchisi.
///
/// Token olish mantiqi AccountSyncService'dan ajratilgan.
/// Asosiy CloudSync auth hali `promoServiceProvider.ensureSession` orqali.
/// Bu servis token keshlash va signOut tozalash uchun ishlatiladi.
class GoogleAuthService extends StateNotifier<GoogleAuthState> {
  final NativeChannel _native;
  final PrefsStore _prefs;

  String? _token;
  DateTime? _tokenExpiry;

  static const _ownerKey = 'g-owner';

  GoogleAuthService(this._native, this._prefs)
      : super(GoogleAuthState(
          email: _prefs.getString(PrefsKeys.gEmail) ?? '',
          displayName: _resolveName(_prefs),
        ));

  bool get hasValidToken =>
      _token != null &&
      _token!.isNotEmpty &&
      _tokenExpiry != null &&
      DateTime.now().isBefore(_tokenExpiry!.subtract(const Duration(seconds: 60)));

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
        onTimeout: () => throw Exception('Google javob bermadi'),
      );
    } finally {
      await sub.cancel();
    }
  }

  static String _resolveName(PrefsStore prefs) {
    final n = prefs.getString(PrefsKeys.gName) ?? '';
    final c = prefs.getString(PrefsKeys.gCname) ?? '';
    if (n.isNotEmpty) return n;
    if (c.isNotEmpty) return c;
    return prefs.getString(PrefsKeys.gEmail) ?? '';
  }

  /// Prefs + native holatini yangilash (AccountSyncService.signIn muvaffaqiyatidan keyin chaqiriladi).
  void markLinked({required String email, String? displayName}) {
    state = state.copyWith(
      email: email,
      displayName: displayName ?? _resolveName(_prefs),
      status: 'Ulandi: $email',
      busy: false,
    );
  }

  Future<void> signOut() async {
    final email = _prefs.getString(PrefsKeys.gEmail) ?? '';
    if (email.isNotEmpty) await _prefs.setString(_ownerKey, email);
    _token = null;
    _tokenExpiry = null;
    try {
      await _native.gForget();
    } catch (e, st) {
      AppLog.error(e, st, 'google_auth');
    }
    for (final k in [
      PrefsKeys.gEmail,
      PrefsKeys.gName,
      PrefsKeys.gCname,
      'g-su',
      'g-last',
      'g-xh',
      PrefsKeys.gDirtyMeta,
    ]) {
      await _prefs.remove(k);
    }
    state = const GoogleAuthState(status: 'Akkaunt uzildi');
  }
}

/// Wiring: main yoki cloud modulda
/// ```dart
/// final googleAuthProvider = StateNotifierProvider<GoogleAuthService, GoogleAuthState>((ref) {
///   return GoogleAuthService(
///     ref.watch(nativeChannelProvider),
///     ref.watch(prefsStoreProvider),
///   );
/// });
/// ```
