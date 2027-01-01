part of 'focus_store.dart';

extension FocusStoreActions on FocusStore {
  String addTask(String name) {
    final id = 't${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
    d[K.tasks] = [for (final t in tasks) t.raw, {K.id: id, K.n: name}];
    _changed();
    return id;
  }

  void renameTask(String id, String name) {
    d[K.tasks] = [for (final t in tasks) t.id == id ? {...t.raw, K.n: name} : t.raw];
    _changed();
  }

  void deleteTask(String id) {
    // Mavjud daraxtlar (seanslar) va statistika o'zgarmaydi; daraxt ustidagi nom ham saqlanib qoladi.
    final name = '${task(id)?.rawName ?? ''}';
    if (name.isNotEmpty && d[K.ses] is List) {
      d[K.ses] = [
        for (final s in sessions) s.taskKey == id && s.keptName == null ? {...s.raw, K.kn: name} : s.raw,
      ];
    }
    d[K.tasks] = [
      for (final t in tasks)
        if (t.id != id) t.raw,
    ];
    if (selected == id) d[K.sel] = null;
    _changed();
  }

  void start(int minutes, {bool brk = false, String? taskId, String? note}) {
    final sp = brk ? null : nextTree;
    if (!brk) d[K.nx] = null;
    d[K.run] = {
      K.end: DateTime.now().millisecondsSinceEpoch + minutes * 60000,
      K.tot: minutes * 60,
      K.m: minutes,
      K.brk: brk ? 1 : 0,
      K.p: null,
      K.k: taskId,
      K.sp: sp,
      if (!brk && note != null && note.trim().isNotEmpty) K.nt: note.trim(),
    };
    _minimized = false;
    section = null;
    _loop();
    _changed();
  }

  /// Sekundomer seansini boshlaydi (0:00 dan).
  void startStopwatch({String? taskId, String? note}) {
    final sp = nextTree;
    d[K.nx] = null;
    d[K.run] = {
      K.sw: 1,
      K.st: DateTime.now().millisecondsSinceEpoch,
      K.tot: kStopwatchFullMinutes * 60,
      K.m: 0,
      K.brk: 0,
      K.p: null,
      K.k: taskId,
      K.sp: sp,
      if (note != null && note.trim().isNotEmpty) K.nt: note.trim(),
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
    if (r.isStopwatch) {
      if (!r.isPaused) {
        r.pausedSeconds = max(0, (now - r.startedAt) ~/ 1000);
      } else {
        r.startedAt = now - r.pausedSeconds * 1000;
        r.pausedSeconds = null;
      }
      d[K.run] = r.raw;
      _changed();
      return;
    }
    if (!r.isPaused) {
      r.pausedSeconds = max(0, ((r.endsAt - now) / 1000).round());
    } else {
      r.endsAt = now + r.pausedSeconds * 1000;
      r.pausedSeconds = null;
    }
    d[K.run] = r.raw;
    _changed();
  }

  void addFive() {
    final r = run;
    if (r == null || isStopwatch) return;
    if (r.isPaused) {
      r.pausedSeconds = r.pausedSeconds + 300;
    } else {
      r.endsAt = r.endsAt + 300000;
    }
    r.totalSeconds = (r.totalSeconds ?? 0) + 300;
    if (!isBreak) r.minutes = r.minutes + 5;
    d[K.run] = r.raw;
    _changed();
  }

  void stop() {
    d[K.run] = null;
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
    final secs = paused ? elapsed : max(0, (now - r.startedAt) ~/ 1000);
    d[K.run] = null;
    _timer?.cancel();
    final ok = secs >= kStopwatchMinSeconds;
    if (ok) {
      d[K.ses] = [
        for (final s in sessions) s.raw,
        {K.t: now, K.m: secs ~/ 60, K.k: r.taskKey, K.s: r.tree ?? 0, K.sw: 1, if (r.rawNote != null) K.nt: r.rawNote},
      ];
    }
    event = ok ? FocusEvent.swDone : FocusEvent.swShort;
    if (_sp.loadPrefs().vibe) HapticFeedback.vibrate();
    _changed();
    return ok;
  }

  /// Bog'dagi daraxt (seans) izohini o'zgartiradi; bo'sh qiymat izohni o'chiradi.
  /// Seans vaqt tamg'asi ('t') bo'yicha topiladi.
  void setSessionNote(FocusSession session, String note) {
    final t = session.rawTime;
    final n = note.trim();
    var hit = false;
    d[K.ses] = [
      for (final s in sessions)
        if (!hit && s.rawTime == t)
          () {
            hit = true;
            final m = {...s.raw};
            if (n.isEmpty) {
              m.remove('nt');
            } else {
              m[K.nt] = n;
            }
            return m;
          }()
        else
          s.raw,
    ];
    _changed();
  }
}
