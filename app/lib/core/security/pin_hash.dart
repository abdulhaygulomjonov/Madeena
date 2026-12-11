import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';

/// PIN faqat tuzlangan xesh (PBKDF2-HMAC-SHA256) ko'rinishida saqlanadi: `v2$iter$salt$hash`.
/// Ochiq PIN hech qayerda saqlanmaydi.
class PinHash {
  PinHash._();

  static const int _iterations = 20000;

  static bool isHashed(String stored) => stored.startsWith('v2\$');

  static String hash(String pin) {
    final rnd = Random.secure();
    final salt = List<int>.generate(16, (_) => rnd.nextInt(256));
    final dk = _pbkdf2(utf8.encode(pin), salt, _iterations);
    return 'v2\$$_iterations\$${base64.encode(salt)}\$${base64.encode(dk)}';
  }

  /// Eski (ochiq) va yangi (xeshlangan) formatni qo'llab-quvvatlaydi.
  static bool verify(String pin, String stored) {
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
    } catch (_) {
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
