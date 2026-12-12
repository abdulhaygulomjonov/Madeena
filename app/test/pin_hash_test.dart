import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/security/pin_hash.dart';

/// Keystore o'rniga: qurilmaga xos kalit bilan HMAC-SHA256 (har qurilma = boshqa kalit).
PinSigner _device(String key) => (b64) async =>
    base64.encode(Hmac(sha256, utf8.encode(key)).convert(base64.decode(b64)).bytes);

Future<String?> _noKeystore(String _) async => null;

void main() {
  test('v3: to\'g\'ri PIN o\'tadi, noto\'g\'ri PIN o\'tmaydi', () async {
    final sign = _device('device-A');
    final stored = await PinHash.create('1234', sign);
    expect(PinHash.isBound(stored), isTrue);
    expect(stored.contains('1234'), isFalse);
    expect(await PinHash.check('1234', stored, sign), isTrue);
    expect(await PinHash.check('1235', stored, sign), isFalse);
  });

  test('v3: boshqa qurilmada (boshqa Keystore kaliti) PIN tasdiqlanmaydi', () async {
    final stored = await PinHash.create('1234', _device('device-A'));
    expect(await PinHash.check('1234', stored, _device('device-B')), isFalse);
  });

  test('v3: Keystore xato bersa tekshiruv muvaffaqiyatsiz (hech qachon true emas)', () async {
    final stored = await PinHash.create('1234', _device('device-A'));
    expect(await PinHash.check('1234', stored, _noKeystore), isFalse);
  });

  test('v3 sinxron verify() orqali tasdiqlanmaydi', () async {
    final stored = await PinHash.create('1234', _device('device-A'));
    expect(PinHash.verify('1234', stored), isFalse);
  });

  test('Keystore yo\'q bo\'lsa v2 ga qaytadi va ishlaydi', () async {
    final stored = await PinHash.create('4321', _noKeystore);
    expect(PinHash.isBound(stored), isFalse);
    expect(PinHash.isHashed(stored), isTrue);
    expect(await PinHash.check('4321', stored, _noKeystore), isTrue);
    expect(await PinHash.check('0000', stored, _noKeystore), isFalse);
  });

  test('eski formatlar (ochiq va v2) hamon tekshiriladi', () async {
    final sign = _device('device-A');
    expect(await PinHash.check('1111', '1111', sign), isTrue);
    expect(await PinHash.check('1112', '1111', sign), isFalse);
    final v2 = PinHash.hash('2222');
    expect(await PinHash.check('2222', v2, sign), isTrue);
    expect(await PinHash.check('2223', v2, sign), isFalse);
  });

  test('buzilgan v3 satri false qaytaradi, xato otmaydi', () async {
    final sign = _device('device-A');
    expect(await PinHash.check('1234', 'v3\$20000\$bad', sign), isFalse);
    expect(await PinHash.check('1234', 'v3\$20000\$!!!\$???', sign), isFalse);
  });
}
