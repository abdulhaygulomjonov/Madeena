import 'dart:collection';
import 'dart:developer' as developer;

/// Xatolarni jim yutmaslik uchun yagona joy.
///
/// Oxirgi [maxEntries] ta xato xotirada saqlanadi (xatolik haqida hisobot
/// yuborish yoki sozlamalarda ko'rsatish uchun), hammasi `developer.log`
/// orqali logcat / DevTools'ga ham yoziladi. Bu sinf hech qachon o'zi xato bermaydi.
class AppLog {
  AppLog._();

  static const int maxEntries = 150;
  static final Queue<String> _recent = Queue<String>();

  /// Eng yangisi oxirida.
  static List<String> get recent => List.unmodifiable(_recent);

  static void error(Object error, [StackTrace? stack, String? where]) {
    try {
      final msg = '${where != null ? '[$where] ' : ''}$error';
      developer.log(msg, name: 'Madeena', level: 900, error: error, stackTrace: stack);
      _recent.addLast('${DateTime.now().toIso8601String()} $msg');
      while (_recent.length > maxEntries) {
        _recent.removeFirst();
      }
    } catch (_) {
      // Log yozishning o'zi xato bersa ham ilova ishlashda davom etadi.
    }
  }

  static void clear() => _recent.clear();
}
