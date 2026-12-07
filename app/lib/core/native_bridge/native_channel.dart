import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Typed MethodChannel bridge corresponding 1:1 to `NativeApi.java` (82 methods).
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
  Future<bool> a11yOn() async => (await _invoke<bool>('a11yOn')) ?? false;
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

  // --- Launcher & Apps ---
  Future<bool> isHome() async => (await _invoke<bool>('isHome')) ?? false;
  Future<bool> homeDefault() async => (await _invoke<bool>('homeDefault')) ?? false;
  Future<void> homeSet() => _invoke('homeSet');
  Future<bool> launchApp(String pkg) async =>
      (await _invoke<bool>('launchApp', {'pkg': pkg})) ?? false;
  Future<void> appInfo(String pkg) => _invoke('appInfo', {'pkg': pkg});
  Future<String?> appIcon(String pkg) => _invoke<String>('appIcon', {'pkg': pkg});
  Future<String> blkApps() async => (await _invoke<String>('blkApps')) ?? '[]';
  Future<bool> setWall(String dataUrl) async =>
      (await _invoke<bool>('setWall', {'dataUrl': dataUrl})) ?? false;
  Future<String> shortcuts(String pkg) async =>
      (await _invoke<String>('shortcuts', {'pkg': pkg})) ?? '[]';
  Future<bool> startShortcut(String pkg, String id) async =>
      (await _invoke<bool>('startShortcut', {'pkg': pkg, 'id': id})) ?? false;
  Future<int> lockScreen() async => (await _invoke<int>('lockScreen')) ?? 0;
  Future<int> openSysLauncher() async => (await _invoke<int>('openSysLauncher')) ?? 0;
  Future<int> recents() async => (await _invoke<int>('recents')) ?? 0;

  // --- Content Blocker ("Alloh bor") ---
  Future<String> blkState() async => (await _invoke<String>('blkState')) ?? '{}';
  Future<void> blkTexts(String json) => _invoke('blkTexts', {'json': json});
  Future<String> blkRelease() async => (await _invoke<String>('blkRelease')) ?? '{}';
  Future<void> relLockStart() => _invoke('relLockStart');
  Future<int> relLockLeft() async => (await _invoke<int>('relLockLeft')) ?? 0;
  Future<void> blkOpenA11y() => _invoke('blkOpenA11y');
  Future<String> alGet() async => (await _invoke<String>('alGet')) ?? '{}';
  Future<String> alEnable(String pw, String waitMs) async =>
      (await _invoke<String>('alEnable', {'pw': pw, 'waitMs': waitMs})) ?? '{}';
  Future<String> alRequestOff(String pw) async =>
      (await _invoke<String>('alRequestOff', {'pw': pw})) ?? '{}';
  Future<void> alCancelOff() => _invoke('alCancelOff');
  Future<String> alOff(String pw) async =>
      (await _invoke<String>('alOff', {'pw': pw})) ?? '{}';
  Future<String> alWords(String json) async =>
      (await _invoke<String>('alWords', {'json': json})) ?? '{}';
  Future<String> sxCfgGet() async => (await _invoke<String>('sxCfgGet')) ?? '{}';
  Future<void> sxCfgSet(String json) => _invoke('sxCfgSet', {'json': json});
  Future<String> sxState() async => (await _invoke<String>('sxState')) ?? '{}';
  Future<bool> sxAsk(String pkg) async =>
      (await _invoke<bool>('sxAsk', {'pkg': pkg})) ?? false;
  Future<void> sxBlock(String pkgs, double ms) =>
      _invoke('sxBlock', {'pkgs': pkgs, 'ms': ms});
  Future<bool> sxUnblock(String pkg) async =>
      (await _invoke<bool>('sxUnblock', {'pkg': pkg})) ?? false;
  Future<String> sxBlocks() async => (await _invoke<String>('sxBlocks')) ?? '[]';
  Future<String> schedGet() async => (await _invoke<String>('schedGet')) ?? '[]';
  Future<String> schedSave(String json) async =>
      (await _invoke<String>('schedSave', {'json': json})) ?? '{}';
  Future<String> nfLog() async => (await _invoke<String>('nfLog')) ?? '[]';
  Future<void> nfClear() => _invoke('nfClear');
  Future<void> nfOpenSettings() => _invoke('nfOpenSettings');

  // --- Floating Helper Button ---
  Future<String> astGet() async => (await _invoke<String>('astGet')) ?? '{}';
  Future<void> astSet(String json) => _invoke('astSet', {'json': json});
  Future<bool> astNative() async => (await _invoke<bool>('astNative')) ?? false;
  Future<void> astVis(bool v) => _invoke('astVis', {'v': v});
  Future<String> astTake() async => (await _invoke<String>('astTake')) ?? '';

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
