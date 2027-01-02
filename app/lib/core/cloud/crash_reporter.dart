import '../models/keys.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';
import 'package:flutter/foundation.dart' show kReleaseMode, visibleForTesting;
import 'package:http/http.dart' as http;
import 'app_check.dart';
import '../../features/promo/promo_service.dart';
import '../app_log.dart';

/// SDKsiz masofaviy xato hisoboti (Firestore REST `crash_reports`).
/// Faqat release rejimida, shaxsiy ma'lumotlarsiz va spam cheklovi bilan yuboradi.
class CrashReporter {
  CrashReporter._();

  /// CI `--dart-define=APP_VERSION=1.0.0+<build raqami>` beradi.
  static const String _appVersion = String.fromEnvironment('APP_VERSION', defaultValue: 'dev');

  /// `firestore.rules` dagi kunlik chegara bilan bir xil bo'lishi shart.
  static const int dailySlots = 200;

  static String docId(DateTime now, int slot) =>
      '${now.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay}_$slot';

  static DateTime _lastSent = DateTime.fromMillisecondsSinceEpoch(0);
  static String _lastMsg = '';

  static const String offKey = 'crash-report-off';

  /// Foydalanuvchi sozlamalardan o'chirishi mumkin.
  static bool enabled = true;

  static final List<(String, String)> _pending = [];
  static bool _draining = false;

  static Future<void> _drain() async {
    _draining = true;
    while (_pending.isNotEmpty && enabled) {
      final wait = const Duration(seconds: 15) - DateTime.now().difference(_lastSent);
      if (wait > Duration.zero) await Future<void>.delayed(wait);
      if (_pending.isEmpty || !enabled) break;
      final (message, where) = _pending.removeAt(0);
      _lastSent = DateTime.now();
      await _send(message, where);
    }
    _draining = false;
  }

  static void report(Object error, StackTrace? stack, [String where = 'app']) {
    if (!kReleaseMode || !enabled) return;
    final clean = describe(error, stack);
    if (clean == _lastMsg && DateTime.now().difference(_lastSent) < const Duration(minutes: 5)) {
      return;
    }
    if (_pending.length >= 5) return;
    _lastMsg = clean;
    _pending.add((clean, where));
    if (!_draining) unawaited(_drain());
  }

  @visibleForTesting
  static String describe(Object error, StackTrace? stack) {
    // FormatException matnida o'qilayotgan ma'lumotning o'zi (`source`) bo'ladi.
    var head = error is FormatException ? 'FormatException: ${error.message}' : '$error';
    if (error is! FormatException && head.contains('FormatException')) {
      head = head.split('\n').first; // boshqa xato ichiga o'ralgan holat
    }
    var out = '$head${stack != null ? '\n$stack' : ''}'
        .replaceAll(RegExp(r'[\w.+-]+@[\w-]+(\.[\w-]+)+'), '<email>')
        .replaceAll(RegExp(r'\?(?=[\w-]+=)[^\s,)]+'), '?...')
        .replaceAll(RegExp(r'/[A-Za-z0-9_.\-/]+/'), '/.../');
    if (out.length > 1400) out = out.substring(0, 1400);
    return out;
  }

  static Future<void> _send(String message, String where) async {
    try {
      final w = where.length > 64 ? where.substring(0, 64) : where;
      final plat = Platform.operatingSystem;
      final body = jsonEncode({
        K.fields: {
          K.appVersion: {K.stringValue: _appVersion},
          K.platform: {K.stringValue: plat.length > 32 ? plat.substring(0, 32) : plat},
          K.where: {K.stringValue: w},
          K.message: {K.stringValue: message},
          K.at: {K.timestampValue: DateTime.now().toUtc().toIso8601String()},
        },
      });
      // Tanlangan o'rin band bo'lsa (409) yana ikki marta boshqasini sinaymiz.
      for (var attempt = 0; attempt < 3; attempt++) {
        final uri = Uri.parse(
          'https://firestore.googleapis.com/v1/projects/${FirebasePromoConfig.projectId}'
          '/databases/(default)/documents/crash_reports'
          '?documentId=${docId(DateTime.now(), Random().nextInt(dailySlots))}'
          '&key=${Uri.encodeComponent(FirebasePromoConfig.apiKey)}',
        );
        final res = await http.post(uri, headers: await appCheckHeaders(uri, {K.ContentType: 'application/json'}), body: body)
            .timeout(const Duration(seconds: 8));
        if (res.statusCode != 409) return;
      }
    } catch (e, st) {
      AppLog.error(e, st, 'crash_reporter');
    }
  }
}
