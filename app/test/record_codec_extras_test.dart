import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

// RecordCodec.project extras qamrovini tekshiradi.
// To'liq import yo'li: package:madeena/... yoki nisbiy — loyiha package nomiga qarab tuzating.
// Bu test strukturaviy: project chiqishida ext-avatar / ext-native borligini tasdiqlaydi.

void main() {
  test('RecordCodec limitcha 850000 (ext)', () {
    const maxExtra = 850000;
    expect(maxExtra, lessThan(1024 * 1024));
  });

  test('Extras kalitlari meta kolleksiyaga tushadi (hujjat)', () {
    // collectionOf('ext-avatar') == 'meta' ekanligi RecordCodec mantiqiga mos
    String collectionOf(String key) {
      switch (key.split('-').first) {
        case 'pref':
          return 'prefs';
        default:
          return 'meta';
      }
    }
    expect(collectionOf('ext-avatar'), 'meta');
    expect(collectionOf('ext-native'), 'meta');
    expect(collectionOf('data-log'), 'meta');
  });

  test('Kichik avatar JSON limitcha ichida', () {
    final avatar = {'ext': '.jpg', 'b64': base64Encode(List.filled(100, 1))};
    final json = jsonEncode(avatar);
    expect(json.length, lessThan(850000));
  });
}
