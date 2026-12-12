import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:http/http.dart' as http;
import '../../features/promo/promo_service.dart';
import '../app_log.dart';

/// SDKsiz masofaviy xato hisoboti (Firestore REST `crash_reports`).
/// Faqat release rejimida, shaxsiy ma'lumotlarsiz va spam cheklovi bilan yuboradi.
class CrashReporter {
  CrashReporter._();

  static const String _appVersion = '1.0.0+1';
  static DateTime _lastSent = DateTime.fromMillisecondsSinceEpoch(0);
  static String _lastMsg = '';

  static void report(Object error, StackTrace? stack, [String where = 'app']) {
    if (!kReleaseMode) return;
    final raw = '$error${stack != null ? '\n$stack' : ''}';
    final clean = _sanitize(raw);
    if (clean == _lastMsg && DateTime.now().difference(_lastSent) < const Duration(minutes: 5)) {
      return;
    }
    if (DateTime.now().difference(_lastSent) < const Duration(seconds: 15)) {
      return;
    }
    _lastSent = DateTime.now();
    _lastMsg = clean;
    unawaited(_send(clean, where));
  }

  static String _sanitize(String s) {
    var out = s.replaceAll(RegExp(r'/[A-Za-z0-9_.\-/]+/'), '/.../');
    if (out.length > 1400) out = out.substring(0, 1400);
    return out;
  }

  static Future<void> _send(String message, String where) async {
    try {
      final uri = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/${FirebasePromoConfig.projectId}'
        '/databases/(default)/documents/crash_reports'
        '?key=${Uri.encodeComponent(FirebasePromoConfig.apiKey)}',
      );
      final w = where.length > 64 ? where.substring(0, 64) : where;
      final plat = Platform.operatingSystem;
      await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'fields': {
                'appVersion': {'stringValue': _appVersion},
                'platform': {'stringValue': plat.length > 32 ? plat.substring(0, 32) : plat},
                'where': {'stringValue': w},
                'message': {'stringValue': message},
                'at': {'timestampValue': DateTime.now().toUtc().toIso8601String()},
              },
            }),
          )
          .timeout(const Duration(seconds: 8));
    } catch (e, st) {
      AppLog.error(e, st, 'crash_reporter');
    }
  }
}
