import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:madeena_app/app/app.dart';
import 'package:madeena_app/core/storage/app_db.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';

/// Testda haqiqiy SQLite yo'q (sqflite faqat qurilmada ishlaydi): xotiradagi soxta baza.
class _FakeAppDb extends AppDb {
  final Map<String, String> _kv = {};

  @override
  Future<void> putBlob(String key, dynamic value) async {
    _kv[key] = value is String ? value : '$value';
  }

  @override
  Future<String?> getBlob(String key) async => _kv[key];
}

void main() {
  testWidgets('App renders Home screen at 360x800 and 412x915 without overflow', (tester) async {
    SharedPreferences.setMockInitialValues({
      'tracker-prefs': '{"theme":"light","sound":true,"vibe":true,"gsync":true,"dk":"19:00","lt":"06:00"}',
    });
    final sp = await SharedPreferences.getInstance();

    for (final size in const [Size(360, 800), Size(412, 915)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(sp),
            appDbProvider.overrideWithValue(_FakeAppDb()),
          ],
          child: const MadeenaApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bosh sahifa'), findsWidgets);
    }

    // Daraxtni olib tashlab, kutib turgan bir martalik taymerlar (masalan 2 soniyalik) tugashiga vaqt beramiz.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
