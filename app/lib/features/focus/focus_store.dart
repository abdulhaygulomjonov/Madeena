// Fokus holati va taymer. Saqlash kalitlari veb ilova bilan bir xil:
// nd-v1, nd-shop, nd-char, nd-theme.
import '../../core/models/focus.dart';
import '../../core/models/keys.dart';
import '../../core/app_log.dart';
import '../../core/native_bridge/native_channel.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/storage/prefs_store.dart';
import 'focus_data.dart';

export '../../core/models/focus.dart';

part 'focus_store_actions.dart';
part 'focus_store_shop.dart';

enum FocusEvent { done, breakDone, swDone, swShort }

/// Sekundomer rejimi: daraxt shu vaqtda (daqiqa) to'liq o'sadi va har shuncha/9 da bosqich almashadi.
const kStopwatchFullMinutes = 45;
const kStopwatchStageMinutes = 5;
/// Shundan qisqa sekundomer seansi bog'ga daraxt qo'shmaydi.
const kStopwatchMinSeconds = 60;

class FocusStats {
  final int sessions, minutes, bestDayMinutes, bestStreak;
  const FocusStats(this.sessions, this.minutes, this.bestDayMinutes, this.bestStreak);
  double get hours => minutes / 60;
  double value(Metric m) => switch (m) {
        Metric.sessions => sessions.toDouble(),
        Metric.hours => hours,
        Metric.streak => bestStreak.toDouble(),
        Metric.day => bestDayMinutes / 60,
      };
}

String dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';
int _int(Object? v, [int def = 0]) => v is num ? v.toInt() : def;

class FocusStore extends ChangeNotifier with WidgetsBindingObserver {
  final PrefsStore _sp;
  late Map<String, Object?> d;
  Timer? _timer;
  FocusEvent? event;

  /// Har soniyada oshadi. Faqat vaqt ko'rsatadigan vidjetlar shunga quloq soladi,
  /// shuning uchun butun ekran har soniyada qayta qurilmaydi.
  final ValueNotifier<int> ticks = ValueNotifier<int>(0);

  /// Fokus taymeri holatini Android jonli bildirishnomasiga uzatadi.
  final void Function(String json)? _onLive;
  String? _liveSent;

  final Future<String> Function()? _takeLive;
  StreamSubscription<Object?>? _liveSub;

  FocusStore(this._sp, {void Function(String json)? onLive, Future<String> Function()? takeLive, Stream<Object?>? events})
      : _onLive = onLive,
        _takeLive = takeLive {
    _liveSub = events?.listen((e) {
      if (e is Map && e[K.type] == 'focusAct') _pull();
    });
    d = _read('nd-v1');
    _migrateOldKeys();
    _own(['c:h1', 'i:0', 'c:$character', 'i:$island']);
    WidgetsBinding.instance.addObserver(this);
    if (run != null) {
      _loop();
    }
    Future.microtask(_pull);
  }

  /// Bildirishnoma tugmalaridan kelgan amallarni bosilgan vaqti bilan qo'llaydi.
  Future<void> _pull() async {
    try {
      final take = _takeLive;
      if (take != null) {
        for (final e in jsonDecode(await take()) as List) {
          final action = FocusLiveAction(e as Map);
          final at = action.at;
          final r = run;
          if (r == null) break;
          // Vaqt tugaganidan keyin bosilgan tugma hisobga olinmaydi.
          if (!isStopwatch && !paused && at >= r.endsAt) break;
          if (action.isToggle) {
            togglePause(at: at);
          } else if (isStopwatch) {
            finishStopwatch(at: at);
          } else {
            stop();
          }
        }
      }
    } catch (err, stack) {
      AppLog.error(err, stack);
    }
    _syncLive();
    if (run != null) _tick();
  }

  void _syncLive() {
    final r = run;
    final json = jsonEncode(r == null
        ? {K.on: false}
        : {
            K.on: true,
            K.sw: isStopwatch,
            K.brk: isBreak,
            K.snd: _sp.loadPrefs().sound,
            K.paused: paused,
            K.at: isStopwatch ? r.startedAt : r.endsAt,
            K.secs: paused ? r.pausedSeconds : 0,
          });
    if (json == _liveSent) return;
    _liveSent = json;
    _onLive?.call(json);
  }

  // ---- ichki sahifalar ----
  String? section; // 't' | 'i' | 'g'
  bool _minimized = false;

  bool get timerOpen => run != null && !_minimized;

  void openSection(String key) {
    section = key;
    notifyListeners();
  }

  void openRun() {
    _minimized = false;
    section = null;
    notifyListeners();
  }

  /// Ichki sahifani yopadi; yopadigan narsa bo'lmasa false.
  bool back() {
    if (timerOpen) {
      if (run != null) {
        _minimized = true;
        section = null;
      } else {
      }
    } else if (section != null) {
      section = null;
    } else {
      return false;
    }
    notifyListeners();
    return true;
  }

  Map<String, Object?> _read(String key) {
    try {
      final v = jsonDecode(_sp.getString(key) ?? '{}');
      if (v is Map<String, Object?>) return v;
    } catch (err, stack) { AppLog.error(err, stack); }
    return <String, Object?>{};
  }

  void _save() => _sp.setString('nd-v1', jsonEncode(d));
  void _changed() {
    _save();
    _syncLive();
    notifyListeners();
  }

  /// Flutter'ning avvalgi sodda versiyasidagi natijalarni yo'qotmaslik.
  void _migrateOldKeys() {
    if (d.containsKey('ses')) return;
    final n = int.tryParse(_sp.getString('nd-sessions') ?? '') ?? 0;
    final mins = int.tryParse(_sp.getString('nd-minutes') ?? '') ?? 0;
    final stars = int.tryParse(_sp.getString('nd-stars') ?? '');
    d[K.isl] = int.tryParse(_sp.getString('nd-island') ?? '') ?? 0;
    // Sanasi noma'lum: seriya hisobiga ta'sir qilmasligi uchun kun oralatib yoziladi.
    d[K.ses] = [
      for (var i = 0; i < n; i++)
        {
          K.t: DateTime(2000, 1, 1 + i * 2, 12).millisecondsSinceEpoch,
          K.m: mins ~/ n + (i < mins % n ? 1 : 0),
          K.s: i % 6,
        }
    ];
    _save();
    if (stars != null) {
      final wallet = _wallet;
      wallet.spent = (n > 0 ? mins : 0) + wallet.bonus - stars;
      _saveWallet(wallet);
    }
  }

  // ---- o'qish ----
  // Seanslar ro'yxati, kunlik daqiqalar va jami daqiqa faqat `d['ses']` almashganda qayta hisoblanadi.
  Object? _sesSrc;
  List<FocusSession> _sesCache = const [];
  Map<String, int> _dayMins = const {};
  int _totalMins = 0;

  void _refreshSessions() {
    final src = d[K.ses];
    if (src != null && identical(src, _sesSrc)) return;
    _sesSrc = src;
    final list = src is List
        ? src.whereType<Map>().map((e) => FocusSession(e.cast<String, Object?>())).toList()
        : <FocusSession>[];
    final days = <String, int>{};
    var total = 0;
    for (final s in list) {
      final m = s.minutes;
      total += m;
      final k = dayKey(DateTime.fromMillisecondsSinceEpoch(s.time));
      days[k] = (days[k] ?? 0) + m;
    }
    _sesCache = list;
    _dayMins = days;
    _totalMins = total;
  }

  List<FocusSession> get sessions {
    _refreshSessions();
    return _sesCache;
  }
  List<FocusTask> get tasks =>
      ((d[K.tasks] as List?) ?? const []).whereType<Map>().map((e) => FocusTask(e.cast<String, Object?>())).toList();
  FocusTask? task(String? id) {
    for (final t in tasks) {
      if (t.id == id) return t;
    }
    return null;
  }

  FocusRun? get run {
    final r = d[K.run] as Map?;
    return r == null ? null : FocusRun(r.cast<String, Object?>());
  }

  bool get isBreak => run?.isBreak ?? false;
  bool get paused => run?.isPaused ?? false;

  /// Sekundomer: 0 dan yuqoriga sanaydi, tugash vaqti va tanaffus yo'q.
  bool get isStopwatch => run?.isStopwatch ?? false;
  int get elapsed {
    final r = run;
    if (r == null || !r.isStopwatch) return 0;
    if (r.isPaused) return r.pausedSeconds;
    return max(0, ((DateTime.now().millisecondsSinceEpoch - r.startedAt) / 1000).floor());
  }

  int get left {
    final r = run;
    if (r == null || r.isStopwatch) return 0;
    if (r.isPaused) return r.pausedSeconds;
    return max(0, ((r.endsAt - DateTime.now().millisecondsSinceEpoch) / 1000).round());
  }

  /// Ekranda ko'rinadigan soniyalar: sekundomerda o'tgan vaqt, aks holda qolgan vaqt.
  int get shown => isStopwatch ? elapsed : left;

  double get progress {
    if (run == null) return 0;
    if (isStopwatch) return (elapsed / (kStopwatchFullMinutes * 60)).clamp(0.0, 1.0);
    return (1 - left / max(1, run!.totalSeconds ?? 0)).clamp(0.0, 1.0);
  }

  int get stage {
    if (run == null || isBreak) return 1;
    if (isStopwatch) return min(10, 1 + elapsed ~/ (kStopwatchStageMinutes * 60));
    return min(9, 1 + (progress * 9).floor());
  }

  int get len => _int(d[K.len], 25);
  int get breakLen => _int(d[K.brk], 5);
  bool get custom => _int(d[K.cus]) == 1;
  /// "Sekundomer" rejimi tanlanganmi (boshlashdan oldin).
  bool get stopwatchMode => _int(d[K.stw]) == 1;
  String? get selected => d[K.sel] as String?;
  int get island => _int(d[K.isl]).clamp(0, kFocusIslands.length - 1);
  int? get chosenTree {
    final v = d[K.ts];
    return v is num && v >= 0 && v <= 5 ? v.toInt() : null;
  }

  int get nextTree {
    final c = chosenTree;
    if (c != null) return c;
    var n = d[K.nx];
    if (n is! num || n < 0 || n > 5) {
      n = d[K.nx] = Random().nextInt(6);
      _save();
    }
    return n.toInt();
  }

  int speciesOf(FocusSession s) => (s.tree ?? s.time ~/ 60000) % 6;
  int get lastTree => sessions.isEmpty ? 0 : speciesOf(sessions.last);

  int minutesOn(DateTime day) {
    _refreshSessions();
    return _dayMins[dayKey(day)] ?? 0;
  }

  int get todayMinutes => minutesOn(DateTime.now());
  int get totalMinutes {
    _refreshSessions();
    return _totalMins;
  }
  int get streak {
    final n = DateTime.now();
    var day = DateTime(n.year, n.month, n.day, 12);
    if (minutesOn(day) == 0) day = DateTime(day.year, day.month, day.day - 1, 12);
    var c = 0;
    while (minutesOn(day) > 0) {
      c++;
      day = DateTime(day.year, day.month, day.day - 1, 12);
    }
    return c;
  }

  FocusStats get stats {
    final days = <DateTime, int>{};
    for (final s in sessions) {
      final t = DateTime.fromMillisecondsSinceEpoch(s.time);
      final k = DateTime.utc(t.year, t.month, t.day);
      days[k] = (days[k] ?? 0) + s.minutes;
    }
    var best = 0, str = 0, cur = 0;
    DateTime? prev;
    for (final k in days.keys.toList()..sort()) {
      best = max(best, days[k]!);
      cur = prev != null && k.difference(prev).inDays == 1 ? cur + 1 : 1;
      str = max(str, cur);
      prev = k;
    }
    return FocusStats(sessions.length, totalMinutes, best, str);
  }

  // ---- amallar ----
  void setTree(int? i) {
    if (run != null) return;
    d[K.ts] = i;
    if (i == null) d[K.nx] = null;
    _changed();
  }

  void setIsland(int i) {
    if (run != null || !owns('i:$i')) return;
    d[K.isl] = i;
    _changed();
  }

  void setLength(int m, int b, {bool isCustom = false}) {
    d[K.len] = m;
    d[K.brk] = b;
    d[K.cus] = isCustom ? 1 : 0;
    d[K.stw] = 0;
    _changed();
  }

  void setStopwatchMode(bool on) {
    if (run != null) return;
    d[K.stw] = on ? 1 : 0;
    _changed();
  }

  void select(String? id) {
    d[K.sel] = id;
    _changed();
  }

  FocusEvent? takeEvent() {
    final e = event;
    event = null;
    return e;
  }

  void _loop() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final r = run;
    if (r == null) {
      _timer?.cancel();
      return;
    }
    if (isStopwatch) {
      if (!paused) ticks.value++;
      return;
    }
    if (!paused && left <= 0) {
      _finish();
    } else if (!paused) {
      ticks.value++;
    }
  }

  void _finish() {
    final r = run!;
    final brk = isBreak;
    d[K.run] = null;
    _timer?.cancel();
    if (!brk) {
      d[K.ses] = [
        for (final s in sessions) s.raw,
        {K.t: DateTime.now().millisecondsSinceEpoch, K.m: r.minutes, K.k: r.taskKey, K.s: r.tree ?? 0, if (r.rawNote != null) K.nt: r.rawNote},
      ];
    }
    event = brk ? FocusEvent.breakDone : FocusEvent.done;
    if (_sp.loadPrefs().vibe) HapticFeedback.vibrate();
    _changed();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _pull();
  }

  void refresh() => notifyListeners();

  // ---- personaj va rang temasi ----
  String get character {
    final c = _sp.getString(PrefsKeys.ndChar) ?? 'h1';
    return RegExp(r'^h([1-9]|[12][0-9]|3[01])$').hasMatch(c) ? c : 'h1';
  }

  void setCharacter(String c) {
    if (!owns('c:$c')) return;
    _sp.setString(PrefsKeys.ndChar, c);
    notifyListeners();
  }

  String get colorTheme => _sp.getString('nd-theme') ?? 'std';
  void setColorTheme(String id) {
    _sp.setString('nd-theme', id);
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _liveSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

final focusProvider = ChangeNotifierProvider<FocusStore>((ref) {
  final native = ref.read(nativeChannelProvider);
  return FocusStore(ref.watch(prefsStoreProvider), onLive: (json) => native.focusSync(json), takeLive: native.focusTake, events: nativeEvents);
});
