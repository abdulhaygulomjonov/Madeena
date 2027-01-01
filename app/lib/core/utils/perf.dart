import 'dart:async';
import 'dart:ui' show FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

class _Screen {
  int visits = 0, ms = 0, frames = 0, jank = 0, worst = 0, openWorst = 0, stalls = 0, taps = 0;
}

class _Op {
  int n = 0, total = 0, max = 0;
}

/// Ilova ichidagi tezlik o'lchagich. Faqat ekran nomi va vaqtlar yoziladi,
/// foydalanuvchi ma'lumoti yozilmaydi.
class Perf {
  Perf._();
  static final _clock = Stopwatch()..start();
  static final _screens = <String, _Screen>{};
  static final _ops = <String, _Op>{};
  static final _running = <String>[];
  static final _recent = <(int, String)>[];
  static final _events = <String>[];
  static final _errors = <String, int>{};
  static final _notes = <String, String>{};
  static void note(String key, String value) => _notes[key] = value;
  static String _screen = 'home';
  static int _since = 0, _start = 0, _beat = 0;
  static Timer? _timer;
  static FlutterExceptionHandler? _oldError;

  static _Screen get _cur => _screens.putIfAbsent(_screen, _Screen.new);

  static void start() {
    if (_timer != null) return;
    WidgetsBinding.instance.addTimingsCallback(_frames);
    WidgetsBinding.instance.pointerRouter.addGlobalRoute(_pointer);
    _oldError = FlutterError.onError;
    FlutterError.onError = (d) {
      final k = '$_screen: ${d.exception.runtimeType}';
      _errors[k] = (_errors[k] ?? 0) + 1;
      _oldError?.call(d);
    };
    reset();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) => _heartbeat());
  }

  static void stop() {
    if (_timer == null) return;
    _timer!.cancel();
    _timer = null;
    WidgetsBinding.instance.removeTimingsCallback(_frames);
    WidgetsBinding.instance.pointerRouter.removeGlobalRoute(_pointer);
    FlutterError.onError = _oldError;
  }

  static void reset() {
    _screens.clear();
    _ops.clear();
    _recent.clear();
    _events.clear();
    _errors.clear();
    _notes.clear();
    _start = _since = _beat = _clock.elapsedMilliseconds;
    _cur.visits = 1;
  }

  static void screen(String name) {
    if (name == _screen) return;
    final now = _clock.elapsedMilliseconds;
    _cur.ms += now - _since;
    _screen = name;
    _since = now;
    _cur.visits++;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final t = _clock.elapsedMilliseconds - now;
      if (t > _cur.openWorst) _cur.openWorst = t;
    });
  }

  /// Asosiy oqim band bo'lsa taymer kechikadi: bu "bosdim, javob bermadi" holati.
  static void _heartbeat() {
    final now = _clock.elapsedMilliseconds;
    final late = now - _beat - 100;
    _beat = now;
    final state = WidgetsBinding.instance.lifecycleState;
    if (late < 200 || (state != null && state != AppLifecycleState.resumed)) return;
    _cur.stalls++;
    final from = now - late - 300;
    final cause = {..._running, for (final r in _recent) if (r.$1 >= from) r.$2};
    if (_events.length < 30) {
      _events.add('${(now - _start) ~/ 1000}s | $_screen | $late ms | '
          '${cause.isEmpty ? 'noma’lum (ekran qurilishi yoki native)' : cause.join(', ')}');
    }
  }

  static void _frames(List<FrameTiming> list) {
    final s = _cur;
    for (final f in list) {
      final ms = f.totalSpan.inMilliseconds;
      s.frames++;
      if (ms > 32) s.jank++;
      if (ms > s.worst) s.worst = ms;
      if (ms > 150 && _events.length < 30) {
        _events.add('${(_clock.elapsedMilliseconds - _start) ~/ 1000}s | $_screen | kadr $ms ms | '
            'qurish ${f.buildDuration.inMilliseconds}, chizish ${f.rasterDuration.inMilliseconds}');
      }
    }
  }

  static void _pointer(Object event) {
    if (event.runtimeType.toString().contains('PointerUpEvent')) _cur.taps++;
  }

  static Future<T> op<T>(String name, Future<T> Function() run) async {
    final from = _clock.elapsedMilliseconds;
    _running.add(name);
    try {
      return await run();
    } finally {
      _running.remove(name);
      final now = _clock.elapsedMilliseconds;
      _recent.add((now, name));
      if (_recent.length > 20) _recent.removeAt(0);
      final o = _ops.putIfAbsent(name, _Op.new);
      o.n++;
      o.total += now - from;
      if (now - from > o.max) o.max = now - from;
    }
  }

  static String report(String extra) {
    final now = _clock.elapsedMilliseconds;
    _cur.ms += now - _since;
    _since = now;
    final b = StringBuffer()
      ..writeln('MADEENA TEZLIK HISOBOTI')
      ..writeln('Rejim: ${kReleaseMode ? 'release' : 'debug/profile'} | davomiyligi: ${(now - _start) ~/ 1000} s')
      ..writeln('Baza sinovi: $extra')
      ..writeln(_notes.entries.map((e) => '${e.key}: ${e.value}').join('\n'))
      ..writeln('\nEKRANLAR (kirish, vaqt, bosish, kadr, sekin>32ms, eng yomon kadr, ochilish, qotish)');
    for (final e in _screens.entries) {
      final s = e.value;
      b.writeln('${e.key}: ${s.visits}x, ${s.ms ~/ 1000}s, ${s.taps}, ${s.frames}, ${s.jank}, '
          '${s.worst}ms, ${s.openWorst}ms, ${s.stalls}');
    }
    b.writeln('\nAMALLAR (soni, o‘rtacha, eng uzun; kutish vaqti ham kiradi)');
    for (final e in _ops.entries) {
      b.writeln('${e.key}: ${e.value.n}x, ${e.value.total ~/ e.value.n}ms, ${e.value.max}ms');
    }
    b.writeln('\nQOTISHLAR (vaqt | ekran | davomiyligi | shu paytdagi amal)');
    b.writeln(_events.isEmpty ? 'qayd etilmadi' : _events.join('\n'));
    b.writeln('\nXATOLAR');
    b.writeln(_errors.isEmpty ? 'yo‘q' : _errors.entries.map((e) => '${e.key} x${e.value}').join('\n'));
    return b.toString();
  }
}
