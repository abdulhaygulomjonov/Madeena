import '../app_log.dart';
import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show compute, kReleaseMode;

/// Base64 ma'lumotni Keystore kaliti bilan HMAC-SHA256 qilib, base64 qaytaradi (yo'q bo'lsa null).
typedef PinSigner = Future<String?> Function(String dataBase64);

/// PIN faqat tuzlangan xesh (PBKDF2-HMAC-SHA256) ko'rinishida saqlanadi.
/// - `v2$iter$salt$hash`: faqat xesh (eski format).
/// - `v3$iter$salt$mac`: PBKDF2 natijasi yana Android Keystore'dagi chiqarib bo'lmaydigan HMAC kaliti
///   bilan imzolanadi. Kalit qurilmadan chiqmaydi va zaxira nusxaga tushmaydi, shuning uchun
///   saqlangan qiymatni boshqa qurilmada tanlab (brute-force) topib bo'lmaydi.
/// Ochiq PIN hech qayerda saqlanmaydi.
class PinHash {
  PinHash._();

  static const int _iterations = 20000;

  static bool isHashed(String stored) => stored.startsWith('v2\$') || stored.startsWith('v3\$');

  /// Keystore'ga bog'langan (v3) formatmi.
  static bool isBound(String stored) => stored.startsWith('v3\$');

  /// Yangi PIN xeshi. Keystore mavjud bo'lsa v3, bo'lmasa v2 qaytaradi.
  static Future<String> create(String pin, PinSigner sign) async {
    final rnd = Random.secure();
    final salt = List<int>.generate(16, (_) => rnd.nextInt(256));
    final dk = await _derive(utf8.encode(pin), salt, _iterations);
    String? mac;
    try {
      mac = await sign(base64.encode(dk));
    } catch (caughtError, caughtStack) {
      AppLog.error(caughtError, caughtStack, 'pin_hash');
      mac = null;
    }
    if (mac == null || mac.isEmpty) return hash(pin);
    return 'v3\$$_iterations\$${base64.encode(salt)}\$$mac';
  }

  /// Hamma formatlar uchun tekshirish (v3 uchun Keystore imzosi ham kerak).
  static Future<bool> check(String pin, String stored, PinSigner sign) async {
    if (!isBound(stored)) return verify(pin, stored);
    final parts = stored.split('\$');
    if (parts.length != 4) return false;
    final iter = int.tryParse(parts[1]) ?? _iterations;
    try {
      final salt = base64.decode(parts[2]);
      final expected = base64.decode(parts[3]);
      final dk = await _derive(utf8.encode(pin), salt, iter);
      String? mac;
      try {
        mac = await sign(base64.encode(dk));
      } catch (caughtError, caughtStack) {
        AppLog.error(caughtError, caughtStack, 'pin_hash');
        mac = null;
      }
      if (mac == null || mac.isEmpty) return false;
      return _constEq(base64.decode(mac), expected);
    } catch (caughtError, caughtStack) {
      AppLog.error(caughtError, caughtStack, 'pin_hash');
      return false;
    }
  }

  /// Release'da alohida oqimda (ekran qotmaydi). Testlarda isolate kutilmasligi uchun shu oqimda.
  static Future<List<int>> _derive(List<int> password, List<int> salt, int iterations) => kReleaseMode
      ? compute(_deriveJob, (password, salt, iterations))
      : Future.value(_pbkdf2(password, salt, iterations));

  static List<int> _deriveJob((List<int>, List<int>, int) a) => _pbkdf2(a.$1, a.$2, a.$3);

  static bool _constEq(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static String hash(String pin) {
    final rnd = Random.secure();
    final salt = List<int>.generate(16, (_) => rnd.nextInt(256));
    final dk = _pbkdf2(utf8.encode(pin), salt, _iterations);
    return 'v2\$$_iterations\$${base64.encode(salt)}\$${base64.encode(dk)}';
  }

  /// Eski (ochiq) va yangi (xeshlangan) formatni qo'llab-quvvatlaydi.
  static bool verify(String pin, String stored) {
    if (isBound(stored)) return false; // v3 faqat `check` orqali (Keystore kerak)
    if (!isHashed(stored)) return pin == stored;
    final parts = stored.split('\$');
    if (parts.length != 4) return false;
    final iter = int.tryParse(parts[1]) ?? _iterations;
    try {
      final salt = base64.decode(parts[2]);
      final expected = base64.decode(parts[3]);
      final got = _pbkdf2(utf8.encode(pin), salt, iter);
      if (got.length != expected.length) return false;
      var diff = 0;
      for (var i = 0; i < got.length; i++) {
        diff |= got[i] ^ expected[i];
      }
      return diff == 0;
    } catch (caughtError, caughtStack) {
      AppLog.error(caughtError, caughtStack, 'pin_hash');
      return false;
    }
  }

  static List<int> _pbkdf2(List<int> password, List<int> salt, int iterations) {
    final hmac = Hmac(sha256, password);
    final block = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
    final out = List<int>.from(block);
    var u = block;
    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < out.length; j++) {
        out[j] ^= u[j];
      }
    }
    return out;
  }
}
