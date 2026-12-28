// Fokus holati va taymer. Saqlash kalitlari veb ilova bilan bir xil:
// nd-v1, nd-shop, nd-char, nd-theme.
import '../../core/app_log.dart';
import '../../core/native_bridge/native_channel.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/storage/prefs_store.dart';
import '../profile/xp_engine.dart';
import 'focus_data.dart';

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
  late Map<String, dynamic> d;
  Timer? _timer;
  FocusEvent? event;

  /// Har soniyada oshadi. Faqat vaqt ko'rsatadigan vidjetlar shunga quloq soladi,
  /// shuning uchun butun ekran har soniyada qayta qurilmaydi.
  final ValueNotifier<int> ticks = ValueNotifier<int>(0);

  /// Fokus taymeri holatini Android jonli bildirishnomasiga uzatadi.
  final void Function(String json)? _onLive;
  String? _liveSent;

  final Future<String> Function()? _takeLive;
  StreamSubscription<dynamic>? _liveSub;

  FocusStore(this._sp, {void Function(String json)? onLive, Future<String> Function()? takeLive, Stream<dynamic>? events})
      : _onLive = onLive,
        _takeLive = takeLive {
    _liveSub = events?.listen((e) {
      if (e is Map && e['type'] == 'focusAct') _pull();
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
          final at = _int((e as Map)['t']);
          final r = run;
          if (r == null) break;
          // Vaqt tugaganidan keyin bosilgan tugma hisobga olinmaydi.
          if (!isStopwatch && !paused && at >= _int(r['end'])) break;
          if (e['a'] == 'toggle') {
            togglePause(at: at);
          } else if (isStopwatch) {
            finishStopwatch(at: at);
          } else {
            stop(at: at);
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
        ? {'on': false}
        : {
            'on': true,
            'sw': isStopwatch,
            'brk': isBreak,
            'snd': _sp.loadPrefs().sound,
            'paused': paused,
            'at': _int(isStopwatch ? r['st'] : r['end']),
            'secs': paused ? _int(r['p']) : 0,
          });
    if (json == _liveSent) return;
    _liveSent = json;
    _onLive?.call(json);
  }

  // ---- ichki sahifalar ----
  String? section; // 't' | 'i' | 'g'
  String? _openTaskId;
  bool _minimized = false;

  String? get currentTask => task(_openTaskId) == null ? null : _openTaskId;
  bool get timerOpen => run != null ? !_minimized : currentTask != null;

  void openSection(String key) {
    section = key;
    notifyListeners();
  }

  void openTask(String id) {
    _openTaskId = id;
    section = null;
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
        _openTaskId = null;
      }
    } else if (section != null) {
      section = null;
    } else {
      return false;
    }
    notifyListeners();
    return true;
  }

  Map<String, dynamic> _read(String key) {
    try {
      final v = jsonDecode(_sp.getString(key) ?? '{}');
      if (v is Map<String, dynamic>) return v;
    } catch (err, stack) { AppLog.error(err, stack); }
    return <String, dynamic>{};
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
    d['isl'] = int.tryParse(_sp.getString('nd-island') ?? '') ?? 0;
    // Sanasi noma'lum: seriya hisobiga ta'sir qilmasligi uchun kun oralatib yoziladi.
    d['ses'] = [
      for (var i = 0; i < n; i++)
        {
          't': DateTime(2000, 1, 1 + i * 2, 12).millisecondsSinceEpoch,
          'm': mins ~/ n + (i < mins % n ? 1 : 0),
          's': i % 6,
        }
    ];
    _save();
    if (stars != null) {
      final shop = _read('nd-shop');
      shop['spent'] = (n > 0 ? mins : 0) + _int(shop['bonus']) - stars;
      _sp.setString('nd-shop', jsonEncode(shop));
    }
  }

  // ---- o'qish ----
  // Seanslar ro'yxati, kunlik daqiqalar va jami daqiqa faqat `d['ses']` almashganda qayta hisoblanadi.
  Object? _sesSrc;
  List<Map<String, dynamic>> _sesCache = const [];
  Map<String, int> _dayMins = const {};
  int _totalMins = 0;

  void _refreshSessions() {
    final src = d['ses'];
    if (src != null && identical(src, _sesSrc)) return;
    _sesSrc = src;
    final list = src is List
        ? src.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList()
        : <Map<String, dynamic>>[];
    final days = <String, int>{};
    var total = 0;
    for (final s in list) {
      final m = _int(s['m']);
      total += m;
      final k = dayKey(DateTime.fromMillisecondsSinceEpoch(_int(s['t'])));
      days[k] = (days[k] ?? 0) + m;
    }
    _sesCache = list;
    _dayMins = days;
    _totalMins = total;
  }

  List<Map<String, dynamic>> get sessions {
    _refreshSessions();
    return _sesCache;
  }
  List<Map<String, dynamic>> get tasks =>
      ((d['tasks'] as List?) ?? const []).whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
  Map<String, dynamic>? task(String? id) {
    for (final t in tasks) {
      if (t['id'] == id) return t;
    }
    return null;
  }

  Map<String, dynamic>? get run => (d['run'] as Map?)?.cast<String, dynamic>();
  bool get isBreak => _int(run?['brk']) == 1;
  bool get paused => run?['p'] != null;

  /// Sekundomer: 0 dan yuqoriga sanaydi, tugash vaqti va tanaffus yo'q.
  bool get isStopwatch => _int(run?['sw']) == 1;
  int get elapsed {
    final r = run;
    if (r == null || _int(r['sw']) != 1) return 0;
    if (r['p'] != null) return _int(r['p']);
    return max(0, ((DateTime.now().millisecondsSinceEpoch - _int(r['st'])) / 1000).floor());
  }

  int get left {
    final r = run;
    if (r == null || _int(r['sw']) == 1) return 0;
    if (r['p'] != null) return _int(r['p']);
    return max(0, ((_int(r['end']) - DateTime.now().millisecondsSinceEpoch) / 1000).round());
  }

  /// Ekranda ko'rinadigan soniyalar: sekundomerda o'tgan vaqt, aks holda qolgan vaqt.
  int get shown => isStopwatch ? elapsed : left;

  double get progress {
    if (run == null) return 0;
    if (isStopwatch) return (elapsed / (kStopwatchFullMinutes * 60)).clamp(0.0, 1.0);
    return (1 - left / max(1, _int(run!['tot']))).clamp(0.0, 1.0);
  }

  int get stage {
    if (run == null || isBreak) return 1;
    if (isStopwatch) return min(10, 1 + elapsed ~/ (kStopwatchStageMinutes * 60));
    return min(9, 1 + (progress * 9).floor());
  }

  int get len => _int(d['len'], 25);
  int get breakLen => _int(d['brk'], 5);
  bool get custom => _int(d['cus']) == 1;
  /// "Sekundomer" rejimi tanlanganmi (boshlashdan oldin).
  bool get stopwatchMode => _int(d['stw']) == 1;
  String? get selected => d['sel'] as String?;
  int get island => _int(d['isl']).clamp(0, kFocusIslands.length - 1);
  int? get chosenTree {
    final v = d['ts'];
    return v is num && v >= 0 && v <= 5 ? v.toInt() : null;
  }

  int get nextTree {
    final c = chosenTree;
    if (c != null) return c;
    var n = d['nx'];
    if (n is! num || n < 0 || n > 5) {
      n = d['nx'] = Random().nextInt(6);
      _save();
    }
    return n.toInt();
  }

  int speciesOf(Map<String, dynamic> s) => (s['s'] is num ? _int(s['s']) : _int(s['t']) ~/ 60000) % 6;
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
      final t = DateTime.fromMillisecondsSinceEpoch(_int(s['t']));
      final k = DateTime.utc(t.year, t.month, t.day);
      days[k] = (days[k] ?? 0) + _int(s['m']);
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
    d['ts'] = i;
    if (i == null) d['nx'] = null;
    _changed();
  }

  void setIsland(int i) {
    if (run != null || !owns('i:$i')) return;
    d['isl'] = i;
    _changed();
  }

  void setLength(int m, int b, {bool isCustom = false}) {
    d['len'] = m;
    d['brk'] = b;
    d['cus'] = isCustom ? 1 : 0;
    d['stw'] = 0;
    _changed();
  }

  void setStopwatchMode(bool on) {
    if (run != null) return;
    d['stw'] = on ? 1 : 0;
    _changed();
  }

  void select(String? id) {
    d['sel'] = id;
    _changed();
  }

  String addTask(String name) {
    final id = 't${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
    d['tasks'] = [...tasks, {'id': id, 'n': name}];
    _changed();
    return id;
  }

  void renameTask(String id, String name) {
    d['tasks'] = [for (final t in tasks) t['id'] == id ? {...t, 'n': name} : t];
    _changed();
  }

  void deleteTask(String id) {
    // Mavjud daraxtlar (seanslar) va statistika o'zgarmaydi; daraxt ustidagi nom ham saqlanib qoladi.
    final name = '${task(id)?['n'] ?? ''}';
    if (name.isNotEmpty && d['ses'] is List) {
      d['ses'] = [
        for (final s in sessions) s['k'] == id && s['kn'] == null ? {...s, 'kn': name} : s,
      ];
    }
    d['tasks'] = tasks.where((t) => t['id'] != id).toList();
    if (selected == id) d['sel'] = null;
    _changed();
  }

  void start(int minutes, {bool brk = false, String? taskId, String? note}) {
    final sp = brk ? null : nextTree;
    if (!brk) d['nx'] = null;
    d['run'] = {
      'end': DateTime.now().millisecondsSinceEpoch + minutes * 60000,
      'tot': minutes * 60,
      'm': minutes,
      'brk': brk ? 1 : 0,
      'p': null,
      'k': taskId,
      'sp': sp,
      if (!brk && note != null && note.trim().isNotEmpty) 'nt': note.trim(),
    };
    _minimized = false;
    section = null;
    _loop();
    _changed();
  }

  /// Sekundomer seansini boshlaydi (0:00 dan).
  void startStopwatch({String? taskId, String? note}) {
    final sp = nextTree;
    d['nx'] = null;
    d['run'] = {
      'sw': 1,
      'st': DateTime.now().millisecondsSinceEpoch,
      'tot': kStopwatchFullMinutes * 60,
      'm': 0,
      'brk': 0,
      'p': null,
      'k': taskId,
      'sp': sp,
      if (note != null && note.trim().isNotEmpty) 'nt': note.trim(),
    };
    _minimized = false;
    section = null;
    _loop();
    _changed();
  }

  void togglePause({int? at}) {
    final now = at ?? DateTime.now().millisecondsSinceEpoch;
    final r = run;
    if (r == null) return;
    if (_int(r['sw']) == 1) {
      if (r['p'] == null) {
        r['p'] = max(0, (now - _int(r['st'])) ~/ 1000);
      } else {
        r['st'] = now - _int(r['p']) * 1000;
        r['p'] = null;
      }
      d['run'] = r;
      _changed();
      return;
    }
    if (r['p'] == null) {
      r['p'] = max(0, ((_int(r['end']) - now) / 1000).round());
    } else {
      r['end'] = now + _int(r['p']) * 1000;
      r['p'] = null;
    }
    d['run'] = r;
    _changed();
  }

  void addFive() {
    final r = run;
    if (r == null || isStopwatch) return;
    if (r['p'] != null) {
      r['p'] = _int(r['p']) + 300;
    } else {
      r['end'] = _int(r['end']) + 300000;
    }
    r['tot'] = _int(r['tot']) + 300;
    if (!isBreak) r['m'] = _int(r['m']) + 5;
    d['run'] = r;
    _changed();
  }

  /// Bekor qilingan (o'rtada to'xtatilgan) taymer seanslari — Profil ballaridagi jarima uchun.
  List<Map<String, dynamic>> get cancels =>
      ((d['can'] as List?) ?? const []).whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();

  /// Kunlik maqsad (daqiqa): shu kuni kamida shuncha fokus qilinsa seriya (streak) davom etadi.
  int get dailyGoal => _int(d['dg'], kDefaultDailyGoal).clamp(5, 600).toInt();

  void setDailyGoal(int minutes) {
    d['dg'] = minutes.clamp(5, 600).toInt();
    _changed();
  }

  /// Hozir to'xtatilsa necha ball jarima bo'ladi (0 — jarimasiz: tanaffus, sekundomer yoki 1 daqiqadan kam).
  int get cancelPenaltyNow {
    final r = run;
    if (r == null || isBreak || isStopwatch) return 0;
    final doneSec = max(0, _int(r['tot']) - left);
    return doneSec >= kCancelGraceSeconds ? cancelPenalty({'m': _int(r['m'])}) : 0;
  }

  void stop({int? at}) {
    final now = at ?? DateTime.now().millisecondsSinceEpoch;
    final r = run;
    if (r != null && !isBreak && !isStopwatch) {
      final remain = paused ? left : max(0, ((_int(r['end']) - now) / 1000).round());
      final doneSec = max(0, _int(r['tot']) - remain);
      if (doneSec >= kCancelGraceSeconds) {
        final old = cancels;
        d['can'] = [
          ...old.skip(max(0, old.length - 199)),
          {'t': now, 'm': _int(r['m']), 'e': doneSec ~/ 60},
        ];
      }
    }
    d['run'] = null;
    _timer?.cancel();
    _changed();
  }

  /// Sekundomerni to'xtatadi: kamida 1 daqiqa bo'lsa seans "bajarildi" hisoblanadi
  /// va daraxt bog'ga o'tgan daqiqalar bilan qo'shiladi. Aks holda hech narsa saqlanmaydi.
  /// Daraxt qo'shilgan bo'lsa true.
  bool finishStopwatch({int? at}) {
    final now = at ?? DateTime.now().millisecondsSinceEpoch;
    final r = run;
    if (r == null || !isStopwatch) return false;
    final secs = paused ? elapsed : max(0, (now - _int(r['st'])) ~/ 1000);
    d['run'] = null;
    _timer?.cancel();
    final ok = secs >= kStopwatchMinSeconds;
    if (ok) {
      d['ses'] = [
        ...sessions,
        {'t': now, 'm': secs ~/ 60, 'k': r['k'], 's': _int(r['sp']), 'sw': 1, if (r['nt'] != null) 'nt': r['nt']},
      ];
    }
    event = ok ? FocusEvent.swDone : FocusEvent.swShort;
    if (_sp.loadPrefs().vibe) HapticFeedback.vibrate();
    _changed();
    return ok;
  }

  /// Bog'dagi daraxt (seans) izohini o'zgartiradi; bo'sh qiymat izohni o'chiradi.
  /// Seans vaqt tamg'asi ('t') bo'yicha topiladi.
  void setSessionNote(Map<String, dynamic> session, String note) {
    final t = session['t'];
    final n = note.trim();
    var hit = false;
    d['ses'] = [
      for (final s in sessions)
        if (!hit && s['t'] == t)
          () {
            hit = true;
            final m = {...s};
            if (n.isEmpty) {
              m.remove('nt');
            } else {
              m['nt'] = n;
            }
            return m;
          }()
        else
          s,
    ];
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
    d['run'] = null;
    _timer?.cancel();
    if (!brk) {
      d['ses'] = [
        ...sessions,
        {'t': DateTime.now().millisecondsSinceEpoch, 'm': _int(r['m']), 'k': r['k'], 's': _int(r['sp']), if (r['nt'] != null) 'nt': r['nt']},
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

  // ---- do'kon (1 daqiqa fokus = 1 yulduz) ----
  List<String> get _owned => ((_read('nd-shop')['own'] as List?) ?? const []).map((e) => '$e').toList();

  void _own(List<String> keys) {
    final shop = _read('nd-shop');
    final own = _owned;
    var changed = false;
    for (final k in keys) {
      if (!own.contains(k)) {
        own.add(k);
        changed = true;
      }
    }
    if (!changed) return;
    shop['own'] = own;
    _sp.setString('nd-shop', jsonEncode(shop));
  }

  bool owns(String key) {
    if (key.startsWith('c:')) {
      final need = kEarnHours[key.substring(2)];
      if (need != null && totalMinutes / 60 >= need) return true;
    }
    return _owned.contains(key);
  }

  int get balance {
    final shop = _read('nd-shop');
    return max(0, totalMinutes + _int(shop['bonus']) - _int(shop['spent']));
  }

  bool buy(String key, int price) {
    if (owns(key) || balance < price) return false;
    final shop = _read('nd-shop');
    shop['own'] = [..._owned, key];
    shop['spent'] = _int(shop['spent']) + price;
    _sp.setString('nd-shop', jsonEncode(shop));
    notifyListeners();
    return true;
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
