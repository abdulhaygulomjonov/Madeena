import '../models/keys.dart';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/assistive/assist_store.dart';

/// Typed MethodChannel bridge corresponding 1:1 to `NativeApi.java` (82 methods).
/// Native hodisalar uchun YAGONA oqim. Har joyda alohida receiveBroadcastStream()
/// chaqirilsa, tinglovchilar bir-birini uzib qo'yadi.
final Stream<Object?> nativeEvents =
    const EventChannel('uz.sanalar.app/native_events').receiveBroadcastStream();

class NativeChannel {
  static const MethodChannel _ch = MethodChannel('uz.sanalar.app/native');

  /// Sinxronlanadigan Android sozlamasi o'zgarganda chaqiriladi.
  void Function()? onSettingChanged;

  Future<void> _setting(String method, Map<String, Object?> args) async {
    await _invoke<Object?>(method, args);
    onSettingChanged?.call();
  }

  Future<T?> _invoke<T>(String method, [Map<String, Object?>? args]) async {
    try {
      return await _ch.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  // --- Permissions & System ---
  Future<Map<String, Object?>> permState() async {
    final res = await _invoke<String>('permState');
    if (res == null || res.isEmpty) return {};
    return jsonDecode(res) as Map<String, Object?>;
  }

  Future<void> perm(String which) => _invoke('perm', {K.which: which});
  Future<void> winBg(String cssColor) => _invoke('winBg', {K.css: cssColor});
  Future<void> bar({
    required String top,
    required bool topLight,
    required String bot,
    required bool botLight,
  }) =>
      _invoke('bar', {
        K.top: top,
        K.topLight: topLight,
        K.bot: bot,
        K.botLight: botLight,
      });
  Future<void> exitApp() => _invoke('exitApp');
  Future<void> openSite(String url) => _invoke('openSite', {K.url: url});
  Future<bool> bioAvail() async => (await _invoke<bool>('bioAvail')) ?? false;
  Future<void> bioAuth() => _invoke('bioAuth');

  /// Telefon qulfi bilan tasdiqlash: 'ok', 'fail', 'no_lock' (xatoda null).
  Future<String?> devAuth() => _invoke<String>('devAuth');

  Future<bool> exactOk() async => (await _invoke<bool>('exactOk')) ?? true;
  Future<void> exactSettings() => _invoke('exactSettings');

  /// Telefon yoqilganidan beri o'tgan vaqt (soatni o'zgartirish ta'sir qilmaydi).
  Future<int?> elapsed() => _invoke<int>('elapsed');
  Future<int?> bootCount() => _invoke<int>('bootCount');

  /// Android Keystore'dagi PIN kaliti bilan HMAC-SHA256 (base64 → base64). Xato bo'lsa null.
  Future<String?> ksSign(String dataBase64) => _invoke<String>('ksSign', {K.data: dataBase64});

  /// Kalit mavjudmi? `null` = noma'lum (xato): bunda PIN hech qachon o'chirilmaydi.
  Future<bool?> ksHas() => _invoke<bool>('ksHas');

  // --- Notifications ---
  Future<bool> notifSync(String json) async => (await _invoke<bool>('notifSync', {K.json: json})) ?? false;
  Future<bool> notifTest() async => (await _invoke<bool>('notifTest')) ?? false;
  Future<void> notifSettings() => _invoke('notifSettings');
  Future<String?> liveSync(String json) => _invoke<String>('liveSync', {K.json: json});

  Future<void> focusSync(String json) => _invoke('focusSync', {K.json: json});

  Future<String> focusTake() async => (await _invoke<String>('focusTake')) ?? '[]';

  // --- Timeline, Widgets & Lock Screen ---
  Future<void> tlSync(String json) => _invoke('tlSync', {K.json: json});
  Future<String> tlQueue() async => (await _invoke<String>('tlQueue')) ?? '[]';
  Future<void> setLockScr(bool on) => _setting('setLockScr', {K.on: on});
  Future<bool> getLockScr() async => (await _invoke<bool>('getLockScr')) ?? false;
  Future<void> lockScrTest() => _invoke('lockScrTest');
  Future<void> setKeep(bool on) => _setting('setKeep', {K.on: on});
  Future<bool> getKeep() async => (await _invoke<bool>('getKeep')) ?? false;
  Future<void> unlockNow() => _invoke('unlockNow');

  // --- Floating Helper Button ---
  Future<String> astTake() async => (await _invoke<String>('astTake')) ?? '';
  Future<String> astGet() async => (await _invoke<String>('astGet')) ?? '';
  Future<void> astSet(String json) => _setting('astSet', {K.json: json});
  Future<bool> astNative() async => (await _invoke<bool>('astNative')) ?? false;
  Future<void> astVis(bool v) => _invoke('astVis', {K.v: v});
  Future<bool> a11yOn() async => (await _invoke<bool>('a11yOn')) ?? false;
  Future<void> openA11y() => _invoke('openA11y');

  // --- Zikr rejimi (ovoz tugmasi x3) ---
  Future<bool> zkGet() async => (await _invoke<bool>('zkGet')) ?? false;
  Future<void> zkSet(bool on) => _invoke('zkSet', {K.on: on});

  /// Qora oynada sanalgan zikr soni (olingach nolga tushadi).
  Future<int> zkTake() async => (await _invoke<int>('zkTake')) ?? 0;

  // --- Installed apps ---
  Future<List<AssistApp>> appList() async {
    final raw = await _invoke<String>('appList');
    if (raw == null || raw.isEmpty) return const [];
    return AssistApp.parseList(jsonDecode(raw));
  }

  Future<String> appIcon(String pkg) async =>
      (await _invoke<String>('appIcon', {K.pkg: pkg})) ?? '';
  Future<bool> launchApp(String pkg) async =>
      (await _invoke<bool>('launchApp', {K.pkg: pkg})) ?? false;
  Future<bool> homeDefault() async => (await _invoke<bool>('homeDefault')) ?? false;
  Future<int> openSysLauncher() async => (await _invoke<int>('openSysLauncher')) ?? 0;

  // --- Storage & Google Auth ---
  Future<void> gAuth(bool interactive) =>
      _invoke('gAuth', {K.interactive: interactive});
  Future<void> gPick() => _invoke('gPick');
  Future<void> gForget() => _invoke('gForget');

  Future<void> gSetAcc(String email) => _invoke('gSetAcc', {K.email: email});
}

final nativeChannelProvider = Provider<NativeChannel>((ref) => NativeChannel());
