// Fokus ma'lumotlarining tipli ko'rinishi (`nd-v1`, `nd-shop`). Har bir sinf asl Map ustida
// ishlaydi: o'zgartirish o'sha Map'ga yoziladi, saqlash formati o'zgarmagan.
// Saqlashga (`jsonEncode`) doim `raw` beriladi.

import '../utils/json_read.dart';
import 'keys.dart';

int _int(Object? v, [int def = 0]) => v is num ? v.toInt() : def;
int? _intOrNull(Object? v) => v is num ? v.toInt() : null;

/// Tugallangan seans (bog'dagi bitta daraxt).
class FocusSession {
  FocusSession(this.raw);
  final Map<String, Object?> raw;

  /// Tugagan vaqti (ms).
  int get time => _int(raw[K.t]);
  Object? get rawTime => raw[K.t];
  int get minutes => _int(raw[K.m]);

  /// Daraxt turi; eski yozuvlarda bo'lmasligi mumkin.
  int? get tree => _intOrNull(raw[K.s]);
  Object? get taskKey => raw[K.k];
  String? get taskId => asString(raw[K.k]);

  /// O'chirilgan vazifaning saqlab qolingan nomi.
  Object? get keptName => raw[K.kn];
  String get note => '${raw[K.nt] ?? ''}';
  bool get isStopwatch => _int(raw[K.sw]) == 1;
}

class FocusTask {
  FocusTask(this.raw);
  final Map<String, Object?> raw;

  Object? get id => raw[K.id];
  Object? get rawName => raw[K.n];
  String get name => '${raw[K.n]}';
}

/// Davom etayotgan taymer yoki sekundomer.
class FocusRun {
  FocusRun(this.raw);
  final Map<String, Object?> raw;

  bool get isBreak => _int(raw[K.brk]) == 1;
  bool get isStopwatch => _int(raw[K.sw]) == 1;
  bool get isPaused => raw[K.p] != null;

  /// Pauza paytidagi soniyalar: taymerda qolgan, sekundomerda o'tgan.
  int get pausedSeconds => _int(raw[K.p]);
  set pausedSeconds(int? v) => raw[K.p] = v;

  /// Taymer tugaydigan vaqt (ms).
  int get endsAt => _int(raw[K.end]);
  set endsAt(int v) => raw[K.end] = v;

  /// Sekundomer boshlangan vaqt (ms).
  int get startedAt => _int(raw[K.st]);
  set startedAt(int v) => raw[K.st] = v;

  int? get totalSeconds => _intOrNull(raw[K.tot]);
  set totalSeconds(int? v) => raw[K.tot] = v;

  int get minutes => _int(raw[K.m]);
  set minutes(int v) => raw[K.m] = v;

  Object? get taskKey => raw[K.k];
  String? get taskId => asString(raw[K.k]);
  int? get tree => _intOrNull(raw[K.sp]);
  Object? get rawNote => raw[K.nt];
}

/// Do'kon hamyoni (`nd-shop`). Boshqa maydonlar (masalan `grants`) `raw` da saqlanib qoladi.
class FocusWallet {
  FocusWallet(this.raw);
  final Map<String, Object?> raw;

  List<String> get owned {
    final v = raw[K.own];
    return v is List ? v.map((e) => '$e').toList() : <String>[];
  }

  set owned(List<String> v) => raw[K.own] = v;
  int get bonus => _int(raw[K.bonus]);
  int get spent => _int(raw[K.spent]);
  set spent(int v) => raw[K.spent] = v;
}

/// Bildirishnoma tugmasidan kelgan amal.
class FocusLiveAction {
  FocusLiveAction(Map<Object?, Object?> m)
      : at = _int(m[K.t]),
        isToggle = m[K.a] == 'toggle';
  final int at;
  final bool isToggle;
}
