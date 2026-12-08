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

  // --- Notifications & Sound ---
  Future<void> notifSync(String json) => _invoke('notifSync', {'json': json});
  Future<bool> notifTest() async => (await _invoke<bool>('notifTest')) ?? false;
  Future<void> notifSettings() => _invoke('notifSettings');
  Future<String?> liveSync(String json) => _invoke<String>('liveSync', {'json': json});
  Future<void> soundCfg(String json) => _invoke('soundCfg', {'json': json});
  Future<String?> soundInfo() => _invoke<String>('soundInfo');
  Future<void> soundPick() => _invoke('soundPick');
  Future<void> soundClear() => _invoke('soundClear');
  Future<void> soundPreview() => _invoke('soundPreview');

  // --- Timeline, Widgets & Lock Screen ---
  Future<void> tlSync(String json) => _invoke('tlSync', {'json': json});
  Future<String> tlQueue() async => (await _invoke<String>('tlQueue')) ?? '[]';
  Future<void> setLockScr(bool on) => _invoke('setLockScr', {'on': on});
  Future<bool> getLockScr() async => (await _invoke<bool>('getLockScr')) ?? false;
  Future<void> lockScrTest() => _invoke('lockScrTest');
  Future<void> setKeep(bool on) => _invoke('setKeep', {'on': on});
  Future<bool> getKeep() async => (await _invoke<bool>('getKeep')) ?? false;
  Future<void> unlockNow() => _invoke('unlockNow');

  // --- Floating Helper Button ---
  Future<String> astTake() async => (await _invoke<String>('astTake')) ?? '';
  Future<String> astGet() async => (await _invoke<String>('astGet')) ?? '';
  Future<void> astSet(String json) => _invoke('astSet', {'json': json});
  Future<bool> astNative() async => (await _invoke<bool>('astNative')) ?? false;
  Future<void> astVis(bool v) => _invoke('astVis', {'v': v});
  Future<bool> a11yOn() async => (await _invoke<bool>('a11yOn')) ?? false;
  Future<void> blkOpenA11y() => _invoke('blkOpenA11y');

  // --- Installed apps ---
  Future<List<AssistApp>> blkApps() async {
    final raw = await _invoke<String>('blkApps');
    if (raw == null || raw.isEmpty) return const [];
    return AssistApp.parseList(jsonDecode(raw));
  }

  Future<String> appIcon(String pkg) async =>
      (await _invoke<String>('appIcon', {'pkg': pkg})) ?? '';
  Future<bool> launchApp(String pkg) async =>
      (await _invoke<bool>('launchApp', {'pkg': pkg})) ?? false;
  Future<bool> homeDefault() async => (await _invoke<bool>('homeDefault')) ?? false;
  Future<int> openSysLauncher() async => (await _invoke<int>('openSysLauncher')) ?? 0;

  // --- Storage, Vault & Google Auth ---
  Future<bool> recentPerm(bool ask) async =>
      (await _invoke<bool>('recentPerm', {'ask': ask})) ?? false;
  Future<String> recentFiles(int n) async =>
      (await _invoke<String>('recentFiles', {'n': n})) ?? '[]';
  Future<String> readMedia(String id, int idx) async =>
      (await _invoke<String>('readMedia', {'id': id, 'idx': idx})) ?? '';
  Future<bool> vaultPut(String id, String meta, int idx, String b64, bool last) async =>
      (await _invoke<bool>('vaultPut', {
        'id': id,
        'meta': meta,
        'idx': idx,
        'b64': b64,
        'last': last,
      })) ??
      false;
  Future<String> vaultList() async => (await _invoke<String>('vaultList')) ?? '[]';
  Future<String> vaultMeta(String id) async =>
      (await _invoke<String>('vaultMeta', {'id': id})) ?? '{}';
  Future<String> vaultRead(String id, int idx) async =>
      (await _invoke<String>('vaultRead', {'id': id, 'idx': idx})) ?? '';
  Future<bool> vaultDel(String id) async =>
      (await _invoke<bool>('vaultDel', {'id': id})) ?? false;
  Future<bool> saveState(String json) async =>
      (await _invoke<bool>('saveState', {'json': json})) ?? false;
  Future<String> loadState() async => (await _invoke<String>('loadState')) ?? '';
  Future<bool> saveDocBackup(String json) async =>
      (await _invoke<bool>('saveDocBackup', {'json': json})) ?? false;
  Future<bool> saveVaultFile(String name, String mime, String base64) async =>
      (await _invoke<bool>('saveVaultFile', {
        'name': name,
        'mime': mime,
        'base64': base64,
      })) ??
      false;
  Future<void> gAuth(bool interactive) =>
      _invoke('gAuth', {'interactive': interactive});
  Future<void> gPick() => _invoke('gPick');
}

final nativeChannelProvider = Provider<NativeChannel>((ref) => NativeChannel());
