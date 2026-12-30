import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/native_bridge/native_channel.dart';
import 'package:madeena_app/core/storage/app_db.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';
import 'package:madeena_app/core/storage/unified_store.dart';
import 'package:madeena_app/features/home/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sqflite'siz soxta baza: `HomeTimelineNotifier` eski blob'larni so'raganda bo'sh qaytaradi.
class FakeAppDb extends AppDb {
  @override
  Future<String?> getBlob(String key) async => null;
}

/// Xotiradagi SharedPreferences ustiga qurilgan PrefsStore.
Future<(SharedPreferences, PrefsStore)> mockPrefs([Map<String, Object> initial = const {}]) async {
  SharedPreferences.setMockInitialValues(initial);
  final sp = await SharedPreferences.getInstance();
  return (sp, PrefsStore(sp));
}

/// Diskka tegmaydigan UnifiedStore. [data] va [ls] zaxira konverti sifatida qaytariladi;
/// ikkalasi ham bo'sh bo'lsa, `null` qaytadi (ya'ni yangi foydalanuvchi).
UnifiedStore memStore(
  PrefsStore prefs, {
  Map<String, dynamic>? data,
  Map<String, dynamic>? ls,
}) {
  final hasSeed = data != null || ls != null;
  return UnifiedStore(
    prefs,
    backupLoader: () async => hasSeed
        ? <String, dynamic>{
            'app': 'sanalar-va-vazifalar',
            'v': 3,
            'u': 1,
            'data': data ?? <String, dynamic>{},
            'ls': ls ?? <String, dynamic>{},
          }
        : null,
  );
}

/// Soxta bog'liqliklar bilan `HomeTimelineNotifier` (native kanal yo'q bo'lsa jim o'tadi).
Future<HomeTimelineNotifier> makeTimeline(PrefsStore prefs) async {
  final n = HomeTimelineNotifier(FakeAppDb(), prefs, NativeChannel());
  await pumpEventQueue(times: 50);
  return n;
}

String timelineJson(List<Map<String, dynamic>> items) => jsonEncode(items);

/// Widget testlari uchun ProviderScope + MaterialApp.
Widget harness({
  required SharedPreferences sp,
  required UnifiedStore store,
  required Widget child,
  List<Override> overrides = const [],
}) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      unifiedStoreProvider.overrideWithValue(store),
      ...overrides,
    ],
    child: MaterialApp(home: Scaffold(body: child)),
  );
}

/// Telefon o'lchamidagi ko'rinish (balandlikni oshirib, ro'yxatlar to'liq qurilishi uchun).
void usePhoneView(WidgetTester tester, {double height = 1200}) {
  tester.view.physicalSize = Size(400, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Native kanalni (`uz.sanalar.app/native`) va hodisalar kanalini soxtalashtiradi.
/// [results] — metod nomi -> qaytariladigan qiymat; ro'yxatda yo'q metod `null` qaytaradi.
/// [log] berilsa, har bir chaqiruv (nomi va argumentlari bilan) shu ro'yxatga yoziladi.
void mockNative([Map<String, Object?> results = const {}, List<MethodCall>? log]) {
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const ch = MethodChannel('uz.sanalar.app/native');
  const ev = MethodChannel('uz.sanalar.app/native_events');
  m.setMockMethodCallHandler(ch, (call) async {
    log?.add(call);
    return results[call.method];
  });
  // Hodisalar kanali: listen/cancel `null` bilan javob oladi. Tozalanmaydi, chunki vidjet
  // dispose bo'lganda `cancel` kelishi mumkin va javobsiz qolsa FlutterError chiqadi.
  m.setMockMethodCallHandler(ev, (call) async => null);
}

/// `path_provider` ni vaqtinchalik papkaga yo'naltiradi (saqlash `saveWork` diskka yozadi).
/// Papka sinxron yaratiladi: widget testida haqiqiy async I/O kutib bo'lmaydi.
void mockPathProvider() {
  final dir = Directory.systemTemp.createTempSync('madeena_test_');
  addTearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });
  const ch = MethodChannel('plugins.flutter.io/path_provider');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(ch, (call) async => dir.path);
}
