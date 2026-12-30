import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../app/l10n/strings_ui.dart';

/// Xatoni foydalanuvchiga tushunarli matnga aylantiradi.
/// Texnik tafsilot bu yerda yo'qoladi, shuning uchun chaqiruvchi uni `AppLog` ga yozadi.
String userError(Object e) {
  if (e is TimeoutException || e is SocketException || e is http.ClientException) {
    return UiStr.errNet;
  }
  if (e is FileSystemException) return UiStr.errFile;
  if (e is FormatException) {
    // `source` faqat jsonDecode/utf8 kabi tizim xatolarida bo'ladi; o'zimiznikida yo'q.
    return e.source != null ? UiStr.errFormat : e.message;
  }
  if (e is Error) return UiStr.errUnknown;

  final m = e.toString().replaceFirst(RegExp(r'^Exception: '), '').trim();
  if (m.contains('NEEDUI')) return UiStr.errAuth;

  final code = int.tryParse(RegExp(r'^(?:Google xatosi|Xato) (\d{3})').firstMatch(m)?.group(1) ?? '');
  if (code != null) {
    if (code == 401) return UiStr.errAuth;
    if (code == 403) return UiStr.errDenied;
    if (code >= 500) return UiStr.errServer;
    return UiStr.errUnknown;
  }

  final technical = m.isEmpty ||
      m.length > 160 ||
      m.contains('{') ||
      m.contains('Exception') ||
      m.contains('Error') ||
      RegExp(r'^[A-Z0-9_ :.\-]+$').hasMatch(m);
  return technical ? UiStr.errUnknown : m;
}
