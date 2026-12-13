import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_log.dart';
import '../../core/native_bridge/native_channel.dart';
import '../promo/promo_service.dart';

class PushState {
  final bool available, on;
  final String uid, device;
  const PushState({this.available = false, this.on = false, this.uid = '', this.device = ''});
}

/// Qurilma tomoni (testda soxtalashtiriladi).
abstract class PushDevice {
  Future<PushState> state();
  Future<void> save({required bool on, required String uid});
  Future<String?> token();
  Future<void> deleteToken();
  Future<bool> requestPermission();
}

/// Server tomoni: faqat o'z qurilma hujjati.
abstract class PushRegistry {
  Future<String> signIn({required bool interactive});
  Future<void> put(String uid, String device, String token);
  Future<void> remove(String uid, String device);
}

enum PushResult { ok, unavailable, denied, failed }

class PushService {
  final PushDevice device;
  final PushRegistry registry;
  PushService(this.device, this.registry);

  Future<PushState> state() => device.state();

  Future<PushResult> enable() async {
    final s = await device.state();
    if (!s.available) return PushResult.unavailable;
    if (!await device.requestPermission()) return PushResult.denied;
    try {
      final uid = await registry.signIn(interactive: true);
      final token = await device.token();
      if (token == null || token.isEmpty) return PushResult.failed;
      await registry.put(uid, s.device, token);
      await device.save(on: true, uid: uid);
      return PushResult.ok;
    } catch (e, st) {
      AppLog.error(e, st);
      await device.deleteToken();
      return PushResult.failed;
    }
  }

  /// Avval qurilmada o'chiriladi (oflaynda ham ishlaydi), keyin serverdan.
  /// Server o'chmasa, yaroqsiz token keyingi yuborishda tozalanadi.
  Future<void> disable() async {
    final s = await device.state();
    if (!s.on && s.uid.isEmpty) return;
    await device.save(on: false, uid: s.uid);
    await device.deleteToken();
    try {
      final uid = await registry.signIn(interactive: false);
      if (uid == s.uid) await registry.remove(uid, s.device);
      await device.save(on: false, uid: '');
    } catch (e, st) {
      AppLog.error(e, st);
    }
  }

  /// Ilova ochilganda token yangilangan bo'lsa qayta yozadi. Google oynasi ochilmaydi.
  Future<void> sync() async {
    final s = await device.state();
    if (!s.on) {
      if (s.uid.isNotEmpty) await disable(); // chala qolgan o'chirish
      return;
    }
    if (!s.available) return;
    try {
      final uid = await registry.signIn(interactive: false);
      if (uid != s.uid) return disable();
      final token = await device.token();
      if (token != null && token.isNotEmpty) await registry.put(uid, s.device, token);
    } catch (e, st) {
      AppLog.error(e, st);
    }
  }
}

class NativePushDevice implements PushDevice {
  final NativeChannel native;
  NativePushDevice(this.native);

  @override
  Future<PushState> state() async {
    final m = await native.pushState();
    return PushState(
      available: m['available'] == true,
      on: m['on'] == true,
      uid: '${m['uid'] ?? ''}',
      device: '${m['device'] ?? ''}',
    );
  }

  @override
  Future<void> save({required bool on, required String uid}) => native.pushSave(on, uid);
  @override
  Future<String?> token() => native.pushToken();
  @override
  Future<void> deleteToken() => native.pushDelete();

  @override
  Future<bool> requestPermission() async {
    if ((await native.permState())['notif'] == true) return true;
    final back = Completer<void>();
    final listener = AppLifecycleListener(onResume: () {
      if (!back.isCompleted) back.complete();
    });
    try {
      await native.perm('notif');
      await back.future.timeout(const Duration(minutes: 2), onTimeout: () {});
    } finally {
      listener.dispose();
    }
    return (await native.permState())['notif'] == true;
  }
}

class FirestorePushRegistry implements PushRegistry {
  final PromoService fb;
  FirestorePushRegistry(this.fb);

  static String _path(String uid, String device) => 'push_users/$uid/push_devices/$device';

  @override
  Future<String> signIn({required bool interactive}) async {
    // Akkaunt almashgan bo'lishi mumkin: rozilik paytida eski token keshi ishlatilmaydi.
    if (interactive) fb.resetAuth();
    await fb.ensureAuth(interactive: interactive);
    if (fb.uid.isEmpty) throw StateError('uid yo\'q');
    return fb.uid;
  }

  @override
  Future<void> put(String uid, String device, String token) async {
    const root = 'projects/${FirebasePromoConfig.projectId}/databases/(default)/documents';
    await fb.apiRaw('POST', ':commit', {
      'writes': [
        {
          'update': {
            'name': '$root/${_path(uid, device)}',
            'fields': {
              'token': {'stringValue': token},
              'platform': {'stringValue': 'android'},
            },
          },
          'updateTransforms': [
            {'fieldPath': 'updatedAt', 'setToServerValue': 'REQUEST_TIME'}
          ],
        }
      ],
    });
  }

  @override
  Future<void> remove(String uid, String device) async {
    await fb.apiRaw('DELETE', '/${_path(uid, device)}');
  }
}

final pushServiceProvider = Provider<PushService>((ref) => PushService(
      NativePushDevice(ref.watch(nativeChannelProvider)),
      FirestorePushRegistry(ref.watch(promoServiceProvider)),
    ));
