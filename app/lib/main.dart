import 'dart:ui' show PlatformDispatcher;
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app/app.dart';
import 'core/app_log.dart';
import 'core/cloud/crash_reporter.dart';
import 'core/storage/prefs_store.dart';
import 'core/utils/prayer_times.dart';
import 'app/l10n/strings_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Hech qanday xato jim o'tib ketmasin: framework va platforma xatolari logga va masofaviy hisobotga yoziladi.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AppLog.error(details.exception, details.stack, 'flutter');
    CrashReporter.report(details.exception, details.stack, 'flutter');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    AppLog.error(error, stack, 'platform');
    CrashReporter.report(error, stack, 'platform');
    return true;
  };
  if (kReleaseMode) {
    // Qizil "xato ekrani" o'rniga foydalanuvchiga tushunarli xabar.
    ErrorWidget.builder = (details) => const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(UiStr.sKutilmaganXatolikEkranniYangil, textAlign: TextAlign.center),
            ),
          ),
        );
  }

  final sp = await SharedPreferences.getInstance();
  CrashReporter.enabled = sp.getString(CrashReporter.offKey) != '1';
  PrayerLocation.load(
    sp.getString(PrayerLocation.prefKey),
    sp.getString(PrayerLocation.customKey),
    sp.getString(PrayerLocation.adjustKey),
  );

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
      ],
      child: const MadeenaApp(),
    ),
  );
}
