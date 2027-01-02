import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/app_log.dart';

void main() {
  test('AppLog kamida 150 ta yozuvni saqlaydi', () {
    expect(AppLog.maxEntries, greaterThanOrEqualTo(150));
  });

  test('l10n ARB fayllari mavjud', () {
    expect(File('l10n.yaml').existsSync(), isTrue);
    expect(File('lib/app/l10n/app_uz.arb').existsSync(), isTrue);
    expect(File('lib/app/l10n/app_en.arb').existsSync(), isTrue);
  });

  test('gradle.properties Jetifier o‘chirilgan', () {
    final gp = File('android/gradle.properties').readAsStringSync();
    expect(gp.contains('android.enableJetifier=false'), isTrue);
  });

  test('AndroidManifest predictive back yoqilgan', () {
    final m = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(m.contains('android:enableOnBackInvokedCallback="true"'), isTrue);
  });
}
