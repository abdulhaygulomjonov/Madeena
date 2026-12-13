import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/assistive/assist_store.dart';

/// Typed MethodChannel bridge corresponding 1:1 to `NativeApi.java` (82 methods).
/// Native hodisalar uchun YAGONA oqim. Har joyda alohida receiveBroadcastStream()
/// chaqirilsa, tinglovchilar bir-birini uzib qo'yadi.
final Stream<dynamic> nativeEvents =
    const EventChannel('uz.sanalar.app/native_events').receiveBroadcastStream();

class NativeChannel {
  static const MethodChannel _ch = MethodChannel('uz.sanalar.app/native');

  /// Sinxronlanadigan Android sozlamasi o'zgarganda chaqiriladi.
  void Function()? onSettingChanged;

  Future<void> _setting(String method, Map<String, dynamic> args) async {
    await _invoke<dynamic>(method, args);
    onSettingChanged?.call();
  }

  Future<T?> _invoke<T>(String method, [Map<String, dynamic>? args]) async {
    try {
      return await _ch.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  // --- Permissions & System ---
  Future<Map<String, dynamic>> permState() async {
    final res = await _invoke<String>('permState');
    if (res == null || res.isEmpty) return {};
    return jsonDecode(res) as Map<String, dynamic>;
  }

  Future<void> perm(String which) => _invoke('perm', {'which': which});
  Future<void> winBg(String cssColor) => _invoke('winBg', {'css': cssColor});
  Future<void> bar({
    required String top,
    required bool topLight,
    required String bot,
    required bool botLight,
  }) =>
      _invoke('bar', {
        'top': top,
        'topLight': topLight,
        'bot': bot,
        'botLight': botLight,
      });
  Future<void> exitApp() => _invoke('exitApp');
  Future<void> openSite(String url) => _invoke('openSite', {'url': url});
  Future<bool> bioAvail() async => (await _invoke<bool>('bioAvail')) ?? false;
  Future<void> bioAuth() => _invoke('bioAuth');

  /// Android Keystore'dagi PIN kaliti bilan HMAC-SHA256 (base64 → base64). Xato bo'lsa null.
  Future<String?> ksSign(String dataBase64) => _invoke<String>('ksSign', {'data': dataBase64});

  /// Kalit mavjudmi? `null` = noma'lum (xato): bunda PIN hech qachon o'chirilmaydi.
  Future<bool?> ksHas() => _invoke<bool>('ksHas');

  // --- Push ---
  Future<Map<Object?, Object?>> pushState() async =>
      (await _invoke<Map<Object?, Object?>>('pushState')) ?? {};
  Future<void> pushSave(bool on, String uid) => _invoke('pushSave', {'on': on, 'uid': uid});
  Future<String?> pushToken() => _invoke<String>('pushToken');
  Future<void> pushDelete() => _invoke('pushDelete');

  // --- Notifications ---
  Future<void> notifSync(String json) => _invoke('notifSync', {'json': json});
  Future<bool> notifTest() async => (await _invoke<bool>('notifTest')) ?? false;
  Future<void> notifSettings() => _invoke('notifSettings');
  Future<String?> liveSync(String json) => _invoke<String>('liveSync', {'json': json});

  Future<void> focusSync(String json) => _invoke('focusSync', {'json': json});

  Future<String> focusTake() async => (await _invoke<String>('focusTake')) ?? '[]';

  // --- Timeline, Widgets & Lock Screen ---
  Future<void> tlSync(String json) => _invoke('tlSync', {'json': json});
  Future<String> tlQueue() async => (await _invoke<String>('tlQueue')) ?? '[]';
  Future<void> setLockScr(bool on) => _setting('setLockScr', {'on': on});
  Future<bool> getLockScr() async => (await _invoke<bool>('getLockScr')) ?? false;
  Future<void> lockScrTest() => _invoke('lockScrTest');
  Future<void> setKeep(bool on) => _setting('setKeep', {'on': on});
  Future<bool> getKeep() async => (await _invoke<bool>('getKeep')) ?? false;
  Future<void> unlockNow() => _invoke('unlockNow');

  // --- Floating Helper Button ---
  Future<String> astTake() async => (await _invoke<String>('astTake')) ?? '';
  Future<String> astGet() async => (await _invoke<String>('astGet')) ?? '';
  Future<void> astSet(String json) => _setting('astSet', {'json': json});
  Future<bool> astNative() async => (await _invoke<bool>('astNative')) ?? false;
  Future<void> astVis(bool v) => _invoke('astVis', {'v': v});
  Future<bool> a11yOn() async => (await _invoke<bool>('a11yOn')) ?? false;
  Future<void> openA11y() => _invoke('openA11y');

  // --- Installed apps ---
  Future<List<AssistApp>> appList() async {
    final raw = await _invoke<String>('appList');
    if (raw == null || raw.isEmpty) return const [];
    return AssistApp.parseList(jsonDecode(raw));
  }

  Future<String> appIcon(String pkg) async =>
      (await _invoke<String>('appIcon', {'pkg': pkg})) ?? '';
  Future<bool> launchApp(String pkg) async =>
      (await _invoke<bool>('launchApp', {'pkg': pkg})) ?? false;
  Future<bool> homeDefault() async => (await _invoke<bool>('homeDefault')) ?? false;
  Future<int> openSysLauncher() async => (await _invoke<int>('openSysLauncher')) ?? 0;

  // --- Storage & Google Auth ---
  Future<void> gAuth(bool interactive) =>
      _invoke('gAuth', {'interactive': interactive});
  Future<void> gPick() => _invoke('gPick');
  Future<void> gForget() => _invoke('gForget');

  // --- Ilova yopiq paytda yuborish (SyncWorker) ---
  Future<bool> bgSave(String pack, {required String email, required int su, required int u, required String mine}) async =>
      (await _invoke<bool>('bgSave', {'pack': pack, 'email': email, 'su': su, 'u': u, 'mine': mine})) ?? false;
  Future<void> bgCancel() => _invoke('bgCancel');
  Future<void> gSetAcc(String email) => _invoke('gSetAcc', {'email': email});
}

final nativeChannelProvider = Provider<NativeChannel>((ref) => NativeChannel());
