import 'dart:convert';

/// Safely decodes JSON payloads into strongly typed maps or lists without
/// throwing [FormatException] or [TypeError] on corrupted/unexpected input.
class JsonRead {
  const JsonRead._();

  /// Decodes [raw] as a `Map<String, dynamic>`, returning `null` if invalid.
  static Map<String, dynamic>? decodeMapOrNull(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
      return null;
    } on FormatException {
      return null;
    }
  }

  /// Decodes [raw] as a `List<dynamic>`, returning an empty list if invalid.
  static List<dynamic> decodeListOrEmpty(String? raw) {
    if (raw == null || raw.isEmpty) return const <dynamic>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) return decoded;
      return const <dynamic>[];
    } on FormatException {
      return const <dynamic>[];
    }
  }
}
