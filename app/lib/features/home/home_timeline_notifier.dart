part of 'home_screen.dart';

class HomeTimelineNotifier extends StateNotifier<List<TimelineItem>> {
  static const _key = 'home-timeline';
  static const _dayStoreKey = 'home-timeline-day';

  final AppDb _db;
  final PrefsStore _prefs;
  final NativeChannel _native;
  String _day = '';
  // Native vidjetga oxirgi muvaffaqiyatli yuborilgan ma'lumot: bir xil bo'lsa qayta yuborilmaydi.
  String _lastWidgetJson = '';

  /// Foydalanuvchi o'zgartirganda chaqiriladi (eslatmalarni qayta rejalash uchun).
  void Function()? onUserChange;

  HomeTimelineNotifier(this._db, this._prefs, this._native) : super([]) {
    _init();
  }

  static String _dayKey(DateTime n) =>
      '${n.year.toString().padLeft(4, '0')}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';

  static String _timeOf(PrayerTimesResult pt, String id) {
    switch (id) {
      case 'p_fajr':
        return pt.fajr;
      case 'p_dhuhr':
        return pt.dhuhr;
      case 'p_asr':
        return pt.asr;
      case 'p_maghrib':
        return pt.maghrib;
      case 'p_isha':
        return pt.isha;
    }
    return '';
  }

  static final RegExp _hhmm = RegExp(r'^\d{1,2}:\d{2}$');

  /// Bo'lim ichida vaqt bo'yicha tartiblaydi (vaqtsizlar oxirida, tartib saqlanadi).
  static List<TimelineItem> _sorted(List<TimelineItem> list) {
    final dec = <(int, TimelineItem)>[for (var i = 0; i < list.length; i++) (i, list[i])];
    String key(TimelineItem it) {
      if (!_hhmm.hasMatch(it.subtitle)) return '99:99';
      return it.subtitle.padLeft(5, '0');
    }

    dec.sort((x, y) {
      final sx = kPrayerSections.indexWhere((e) => e.$1 == x.$2.section);
      final sy = kPrayerSections.indexWhere((e) => e.$1 == y.$2.section);
      if (sx != sy) return sx.compareTo(sy);
      final c = key(x.$2).compareTo(key(y.$2));
      return c != 0 ? c : x.$1.compareTo(y.$1);
    });
    return [for (final e in dec) e.$2];
  }

  Future<void> _init() async {
    await _load();
    await applyWidgetQueue();
  }

  Future<void> _load() async {
    final now = DateTime.now();
    final today = _dayKey(now);
    final pt = PrayerTimesCalculator.calculate(now);
    var raw = _prefs.getString(_key);
    var savedDay = _prefs.getString(_dayStoreKey) ?? '';
    // Avval alohida bazada turardi: bir marta ko'chiriladi, shunda bulutga ham boradi.
    final fromDb = raw == null;
    if (fromDb) {
      raw = await _db.getBlob('home_timeline');
      savedDay = await _db.getBlob('home_timeline_day') ?? '';
    }
    if (raw != null && raw.isNotEmpty) {
      try {
        var list = (jsonDecode(raw) as List)
            .map((e) => TimelineItem.fromJson(e as Map<String, Object?>))
            .toList();
        if (savedDay != today) {
          // Yangi kun: belgilar tozalanadi, namoz vaqtlari yangilanadi.
          // Sanasi o'tgan va bajarilgan bir martalik vazifalar olib tashlanadi.
          list = [
            for (final it in list)
              if (!(it.done && it.isPastOnce(now)))
              it.isPrayer
                  ? it.copyWith(done: false, subtitle: _timeOf(pt, it.id))
                  : it.copyWith(done: false),
          ];
          _day = today;
          state = _sorted(list);
          await _save();
          return;
        }
        _day = today;
        // Namoz vaqti har doim yagona hisob-kitobdan olinadi (saqlangan eski qiymat qolib ketmasin).
        var fixed = false;
        list = [
          for (final it in list)
            if (it.isPrayer && _timeOf(pt, it.id).isNotEmpty && it.subtitle != _timeOf(pt, it.id))
              () {
                fixed = true;
                return it.copyWith(subtitle: _timeOf(pt, it.id));
              }()
            else
              it,
        ];
        state = _sorted(list);
        if (fromDb || fixed) await _save();
        return;
      } catch (err, stack) { AppLog.error(err, stack); }
    }
    _day = today;
    state = _sorted([
      TimelineItem(id: 'p_fajr', section: 'fajr', title: UiStr.sBomdodNamozi, subtitle: pt.fajr, isPrayer: true),
      TimelineItem(id: 'p_dhuhr', section: 'dhuhr', title: UiStr.sPeshinNamozi, subtitle: pt.dhuhr, isPrayer: true),
      TimelineItem(id: 'p_asr', section: 'asr', title: UiStr.sAsrNamozi, subtitle: pt.asr, isPrayer: true),
      TimelineItem(id: 'p_maghrib', section: 'maghrib', title: UiStr.sShomNamozi, subtitle: pt.maghrib, isPrayer: true),
      TimelineItem(id: 'p_isha', section: 'isha', title: UiStr.sXuftonNamozi, subtitle: pt.isha, isPrayer: true),
    ]);
    await _save();
  }

  Future<void> _save() async {
    await _prefs.setString(_key, jsonEncode(state.map((e) => e.toJson()).toList()));
    await _prefs.setString(_dayStoreKey, _dayKey(DateTime.now()));
    await _syncNativeWidget();
  }

  Future<void> _saveUser() async {
    await _save();
    onUserChange?.call();
  }

  Future<void> toggle(String id) async {
    state = [
      for (final item in state)
        if (item.id == id) item.copyWith(done: !item.done) else item,
    ];
    await _saveUser();
  }

  /// Kun jadvaliga yangi vazifa qo'shadi (tahrirlash ekranidan).
  Future<void> add(
      {required String section,
      required String title,
      String time = '',
      List<int> days = const [],
      List<int> mdays = const [],
      List<int> hmdays = const [],
      int dur = 0,
      int rem = -1,
      String date = '',
      bool done = false}) async {
    final id = 'c_${DateTime.now().microsecondsSinceEpoch}';
    state = _sorted([
      ...state,
      TimelineItem(
          id: id,
          section: section,
          title: title,
          subtitle: time,
          days: date.isEmpty ? days : const [],
          mdays: date.isEmpty ? mdays : const [],
          hmdays: date.isEmpty ? hmdays : const [],
          dur: dur,
          rem: rem,
          date: date,
          done: done),
    ]);
    await _saveUser();
  }

  Future<void> edit(String id,
      {required String section,
      required String title,
      String time = '',
      List<int> days = const [],
      List<int> mdays = const [],
      List<int> hmdays = const [],
      int dur = 0,
      int rem = -1,
      String date = ''}) async {
    state = _sorted([
      for (final it in state)
        if (it.id == id && !it.isPrayer)
          TimelineItem(
              id: it.id,
              section: section,
              title: title,
              subtitle: time,
              done: it.done,
              days: date.isEmpty ? days : const [],
              mdays: date.isEmpty ? mdays : const [],
              hmdays: date.isEmpty ? hmdays : const [],
              dur: dur,
              rem: rem,
              date: date)
        else
          it,
    ]);
    await _saveUser();
  }

  static String _sortKey(TimelineItem it) =>
      _hhmm.hasMatch(it.subtitle) ? it.subtitle.padLeft(5, '0') : '99:99';

  /// Vazifani bo'lim ichida yuqoriga (-1) / pastga (+1) siljitish uchun qo'shni indeks (yo'q bo'lsa -1).
  /// Vaqti bor vazifalar vaqt bo'yicha tartiblanadi, shuning uchun faqat vaqti bir xil
  /// (yoki ikkalasida ham vaqt yo'q) bo'lgan qo'shni vazifa bilan o'rin almashadi.
  int _moveTarget(String id, int dir) {
    final i = state.indexWhere((e) => e.id == id);
    if (i < 0 || state[i].isPrayer) return -1;
    final j = i + dir;
    if (j < 0 || j >= state.length) return -1;
    final a = state[i];
    final b = state[j];
    if (b.isPrayer || a.section != b.section || _sortKey(a) != _sortKey(b)) return -1;
    return j;
  }

  bool canMove(String id, int dir) => _moveTarget(id, dir) >= 0;

  Future<void> move(String id, int dir) async {
    final j = _moveTarget(id, dir);
    if (j < 0) return;
    final i = state.indexWhere((e) => e.id == id);
    final list = [...state];
    final tmp = list[i];
    list[i] = list[j];
    list[j] = tmp;
    state = list;
    await _save();
  }

  static const _trashKey = 'pg-trash';

  /// Savat: oxirgi 30 kunda o'chirilgan vazifalar (faqat shu telefonda).
  List<Map<String, Object?>> trash() {
    final limit = DateTime.now().subtract(const Duration(days: 30)).millisecondsSinceEpoch;
    try {
      return [
        for (final e in jsonDecode(_prefs.getString(_trashKey) ?? '[]') as List)
          if (((e as Map)[K.at] as int) >= limit) Map<String, Object?>.from(e),
      ];
    } catch (err, stack) {
      // Buzilgan savat vazifa o'chirishni to'xtatmasin.
      AppLog.error(err, stack);
      return [];
    }
  }

  /// Yangi id beriladi: eski id bulutda o'chirilgan deb belgilangan bo'lishi mumkin.
  Future<void> restoreTrash(int at) async {
    final all = trash();
    final i = all.indexWhere((e) => e[K.at] == at);
    if (i < 0) return;
    final json = Map<String, Object?>.from(all[i][K.items] as Map);
    json[K.id] = 'r${DateTime.now().microsecondsSinceEpoch}';
    state = _sorted([...state, TimelineItem.fromJson(json)]);
    await _saveUser();
    all.removeAt(i);
    await _prefs.setString(_trashKey, jsonEncode(all));
  }

  Future<void> remove(String id) async {
    final gone = [
      for (final it in state)
        if (it.id == id && !it.isPrayer)
          {K.at: DateTime.now().microsecondsSinceEpoch ~/ 1000, K.items: it.toJson()},
    ];
    if (gone.isNotEmpty) {
      await _prefs.setString(_trashKey, jsonEncode([...trash(), ...gone]));
    }
    state = [
      for (final it in state)
        if (!(it.id == id && !it.isPrayer)) it,
    ];
    await _saveUser();
  }

  /// Vidjet / qulflash ekranida qo'yilgan belgilarni ilovaga o'tkazadi
  /// va yangi kun boshlangan bo'lsa jadvalni yangilaydi.
  Future<void> applyWidgetQueue() async {
    try {
      if (_day != _dayKey(DateTime.now())) await _load();
      final raw = await _native.tlQueue();
      final list = jsonDecode(raw);
      if (list is List && list.isNotEmpty) {
        final today = _dayKey(DateTime.now());
        final items = [...state];
        var changed = false;
        for (final e in list) {
          final s = e.toString();
          final at = s.indexOf('@');
          if (at < 0 || s.substring(0, at) != today) continue;
          final i = items.indexWhere((x) => x.id == s.substring(at + 1));
          if (i < 0) continue;
          items[i] = items[i].copyWith(done: !items[i].done);
          changed = true;
        }
        if (changed) {
          state = items;
          await _saveUser();
          return;
        }
      }
    } catch (err, stack) { AppLog.error(err, stack); }
    await _syncNativeWidget();
  }

  List<Map<String, Object?>> _rowsOf(List<TimelineItem> list, DateTime day) {
    final rows = <Map<String, Object?>>[];
    for (final sec in kPrayerSections) {
      // Faqat shu hafta kuni uchun belgilangan vazifalar (namozlar har kuni).
      final items = list.where((i) => i.section == sec.$1 && i.runsOn(day)).toList();
      if (items.isEmpty) continue;
      if (sec.$1 != 'before_fajr') {
        // Namoz vaqti sarlavhaning o'zida ko'rinadi (masalan "Shom" tagida 16:54).
        final pr = items.where((i) => i.isPrayer);
        final pTime = pr.isEmpty ? '' : pr.first.subtitle;
        // Namozning o'zi ham belgilanadigan bo'ladi: bo'lim sarlavhasi (k = namoz id, x = bajarilgani).
        // Aks holda faqat qo'shimcha vazifalar bajarilsa ham "Barchasi bajarildi" chiqib qolardi.
        rows.add({
          K.ty: 's',
          K.t: sec.$2,
          K.u: pTime,
          K.k: pr.isEmpty ? '' : pr.first.id,
          K.x: pr.isNotEmpty && pr.first.done ? 1 : 0,
        });
      }
      for (final it in items) {
        // Namoz sarlavhasi tagida shu namozning o'zi qayta ko'rinmasin (qulf ekrani va vidjetda 2 tadan bo'lmasin).
        if (it.isPrayer) continue;
        rows.add({
          K.ty: 't',
          K.t: it.title,
          K.u: it.subtitle,
          K.k: it.id,
          K.x: it.done ? 1 : 0,
        });
      }
    }
    return rows;
  }

  /// Bugungi jadval + keyingi 7 kun (yangi namoz vaqtlari, belgilarsiz).
  /// Native tomon yarim tundan keyin ilovani ochmasdan o'zi shu kunga o'tadi
  /// (TimelineWidget.roll): vidjet va qulflash ekrani avtomatik yangilanadi.
  Future<void> _syncNativeWidget() async {
    final now = DateTime.now();
    final next = <String, Object?>{};
    for (var d = 1; d <= 7; d++) {
      final day = DateTime(now.year, now.month, now.day + d);
      final pt = PrayerTimesCalculator.calculate(day);
      final items = _sorted([
        for (final it in state)
          it.isPrayer
              ? it.copyWith(done: false, subtitle: _timeOf(pt, it.id))
              : it.copyWith(done: false),
      ]);
      next[_dayKey(day)] = _rowsOf(items, day);
    }
    final payload = jsonEncode({
      K.d: _dayKey(now),
      K.rows: _rowsOf(state, now),
      K.next: next,
    });
    if (payload == _lastWidgetJson) return;
    await _native.tlSync(payload);
    _lastWidgetJson = payload;
  }
}

final homeTimelineProvider =
    StateNotifierProvider<HomeTimelineNotifier, List<TimelineItem>>((ref) {
  final n = HomeTimelineNotifier(
    ref.watch(appDbProvider),
    ref.watch(prefsStoreProvider),
    ref.watch(nativeChannelProvider),
  );
  // Vazifa qo'shilsa / o'zgarsa / bajarilsa — eslatmalar qayta rejalanadi.
  n.onUserChange = () => ref.read(notifServiceProvider).syncAllNotifications();
  return n;
});
