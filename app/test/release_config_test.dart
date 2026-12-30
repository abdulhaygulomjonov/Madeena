import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Release sozlamalari tasodifan orqaga qaytib ketmasin.
void main() {
  final gradle = File('android/app/build.gradle.kts').readAsStringSync();
  final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

  test('sinov suffiksi yo\'q', () {
    expect(gradle, isNot(contains('applicationIdSuffix')));
  });

  test('release kalitsiz yig\'ilmaydi', () {
    expect(gradle, contains('ALLOW_DEBUG_SIGNING'));
    expect(gradle, contains('GradleException'));
  });

  test('push relizi debug kalit bilan yig\'ilmaydi', () {
    expect(gradle, contains('GITHUB_EVENT_NAME'));
  });

  test('keng ilova ko\'rish ruxsati yo\'q', () {
    expect(manifest, isNot(contains('android.permission.QUERY_ALL_PACKAGES')));
    expect(manifest, contains('<queries>'));
  });

  test('Play talabi: target API 36', () {
    expect(gradle, contains('targetSdk = 36'));
    expect(manifest, isNot(contains('REQUEST_IGNORE_BATTERY_OPTIMIZATIONS')));
  });

  test('rasm/video ruxsatlari yo\'q', () {
    expect(manifest, isNot(contains('READ_MEDIA_')));
    expect(manifest, isNot(contains('EXTERNAL_STORAGE')));
  });

  test('promo qoidalari repoda bor', () {
    final rules = File('firestore.rules').readAsStringSync();
    expect(rules, contains('match /redemptions/{rid}'));
    expect(rules, contains('match /articles/{id}'));
  });
}
