part of 'focus_store.dart';

extension FocusStoreActions on FocusStore {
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

  void stop() {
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
}
