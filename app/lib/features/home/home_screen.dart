import '../../core/app_log.dart';
import '../../core/utils/hijri_date.dart';
import '../../core/utils/prayer_times.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/app_db.dart';
import '../../core/storage/prefs_store.dart';
import '../library/content_service.dart';
import '../notifications/notif_service.dart';
import '../../app/l10n/strings_ui.dart';
import '../../app/router.dart';
import '../../core/widgets/madeena_icons.dart';

class TimelineItem {
  final String id;
  final String section; // 'before_fajr' | 'fajr' | 'dhuhr' | 'asr' | 'maghrib' | 'isha' | 'after_isha'
  final String title;
  final String subtitle;
  final bool isPrayer;
  final bool done;

  /// Takrorlanadigan hafta kunlari (1 = dushanba ... 7 = yakshanba). Bo'sh bo'lsa — har kuni.
  final List<int> days;

  /// Oyning takrorlanadigan kunlari (1..31). Bo'sh bo'lsa — oy kunlari bo'yicha cheklov yo'q.
  final List<int> mdays;

  /// Hijriy oyning takrorlanadigan kunlari (1..30).
  final List<int> hmdays;

  /// Davomiyligi (daqiqa). 0 — ko'rsatilmagan.
  final int dur;

  /// Eslatma: vaqtidan necha daqiqa oldin. -1 — eslatma yo'q, 0 — aynan vaqtida.
  final int rem;

  /// Bir martalik vazifa sanasi ('YYYY-MM-DD'). Bo'sh bo'lsa — takrorlanadi (days/mdays bo'yicha).
  final String date;

  const TimelineItem({
    required this.id,
    required this.section,
    required this.title,
    this.subtitle = '',
    this.isPrayer = false,
    this.done = false,
    this.days = const [],
    this.mdays = const [],
    this.hmdays = const [],
    this.dur = 0,
    this.rem = -1,
    this.date = '',
  });

  static String isoDay(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Bir martalik vazifaning sanasi o'tib ketganmi.
  bool isPastOnce(DateTime d) => date.isNotEmpty && date.compareTo(isoDay(d)) < 0;

  /// Tugash vaqti (boshlanish + davomiylik), bo'lmasa bo'sh.
  String get endTime {
    final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(subtitle);
    if (m == null || dur <= 0) return '';
    final total = (int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!) + dur) % (24 * 60);
    return '${(total ~/ 60).toString().padLeft(2, '0')}:${(total % 60).toString().padLeft(2, '0')}';
  }

  /// Shu sanada vazifa jadvalda ko'rinadimi.
  bool runsOn(DateTime d) {
    if (isPrayer) return true;
    if (date.isNotEmpty) return date == isoDay(d);
    if (days.isEmpty && mdays.isEmpty && hmdays.isEmpty) return true;
    return days.contains(d.weekday) ||
        mdays.contains(d.day) ||
        (hmdays.isNotEmpty && hmdays.contains(HijriDate.fromGregorian(d).day));
  }

  TimelineItem copyWith({bool? done, String? section, String? title, String? subtitle, List<int>? days, List<int>? mdays}) =>
      TimelineItem(
        id: id,
        section: section ?? this.section,
        title: title ?? this.title,
        subtitle: subtitle ?? this.subtitle,
        isPrayer: isPrayer,
        done: done ?? this.done,
        days: days ?? this.days,
        mdays: mdays ?? this.mdays,
        hmdays: hmdays,
        dur: dur,
        rem: rem,
        date: date,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'sec': section,
        't': title,
        'u': subtitle,
        'pr': isPrayer ? 1 : 0,
        'x': done ? 1 : 0,
        if (days.isNotEmpty) 'd': days,
        if (mdays.isNotEmpty) 'md': mdays,
        if (hmdays.isNotEmpty) 'hmd': hmdays,
        if (dur > 0) 'dur': dur,
        if (rem >= 0) 'rem': rem,
        if (date.isNotEmpty) 'dt': date,
      };

  factory TimelineItem.fromJson(Map<String, dynamic> j) => TimelineItem(
        id: j['id']?.toString() ?? '',
        section: j['sec']?.toString() ?? 'before_fajr',
        title: j['t']?.toString() ?? '',
        subtitle: j['u']?.toString() ?? '',
        isPrayer: j['pr'] == 1,
        done: j['x'] == 1,
        days: [
          if (j['d'] is List)
            for (final x in (j['d'] as List))
              if (x is num && x >= 1 && x <= 7) x.toInt(),
        ],
        mdays: [
          if (j['md'] is List)
            for (final x in (j['md'] as List))
              if (x is num && x >= 1 && x <= 31) x.toInt(),
        ],
        hmdays: [
          if (j['hmd'] is List)
            for (final x in (j['hmd'] as List))
              if (x is num && x >= 1 && x <= 30) x.toInt(),
        ],
        dur: (j['dur'] as num?)?.toInt() ?? 0,
        rem: (j['rem'] as num?)?.toInt() ?? -1,
        date: j['dt']?.toString() ?? '',
      );
}

/// Authoritative prayer-time timeline order (from `block-07.js`):
/// 1. Bomdoddan avval (no header/button)
/// 2. Bomdod -> 3. Peshin -> 4. Asr -> 5. Shom -> 6. Xufton
/// 7. Xuftondan so'ng
const List<(String, String)> kPrayerSections = [
  ('before_fajr', StringsUz.secBeforeFajr),
  ('fajr', StringsUz.secFajr),
  ('dhuhr', StringsUz.secDhuhr),
  ('asr', StringsUz.secAsr),
  ('maghrib', StringsUz.secMaghrib),
  ('isha', StringsUz.secIsha),
  ('after_isha', StringsUz.secAfterIsha),
];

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
    // Avval alohida bazada turardi: bir marta ko'chiriladi, shunda Drive'ga ham boradi.
    final fromDb = raw == null;
    if (fromDb) {
      raw = await _db.getBlob('home_timeline');
      savedDay = await _db.getBlob('home_timeline_day') ?? '';
    }
    if (raw != null && raw.isNotEmpty) {
      try {
        var list = (jsonDecode(raw) as List)
            .map((e) => TimelineItem.fromJson(e as Map<String, dynamic>))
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

  Future<void> remove(String id) async {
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

  List<Map<String, dynamic>> _rowsOf(List<TimelineItem> list, DateTime day) {
    final rows = <Map<String, dynamic>>[];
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
          'ty': 's',
          't': sec.$2,
          'u': pTime,
          'k': pr.isEmpty ? '' : pr.first.id,
          'x': pr.isNotEmpty && pr.first.done ? 1 : 0,
        });
      }
      for (final it in items) {
        // Namoz sarlavhasi tagida shu namozning o'zi qayta ko'rinmasin (qulf ekrani va vidjetda 2 tadan bo'lmasin).
        if (it.isPrayer) continue;
        rows.add({
          'ty': 't',
          't': it.title,
          'u': it.subtitle,
          'k': it.id,
          'x': it.done ? 1 : 0,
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
    final next = <String, dynamic>{};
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
      'd': _dayKey(now),
      'rows': _rowsOf(state, now),
      'next': next,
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

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  List<HadithItem> _hadiths = const [];
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _hadiths = ref.read(contentServiceProvider).getCachedHadiths();
    unawaited(_syncHadiths());
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  Future<void> _syncHadiths() async {
    try {
      final list = await ref.read(contentServiceProvider).syncHadiths();
      if (!mounted) return;
      setState(() => _hadiths = list);
    } catch (e, st) {
      AppLog.error(e, st, 'home_screen');
    }
  }

  HadithItem _todayHadith() {
    if (_hadiths.isEmpty) {
      return const HadithItem(
        id: 'default',
        arabic: StringsUz.homeHadithAr,
        translation: StringsUz.homeHadithUz,
        source: StringsUz.homeHadithSrc,
        order: 0,
        published: true,
      );
    }
    final dayOfYear = _now.difference(DateTime(_now.year, 1, 1)).inDays;
    return _hadiths[dayOfYear % _hadiths.length];
  }

  static const _uzMonths = [
    'yanvar', 'fevral', 'mart', 'aprel', 'may', 'iyun',
    'iyul', 'avgust', 'sentabr', 'oktabr', 'noyabr', 'dekabr',
  ];

  String _gregorianShort(DateTime d) => '${d.day}-${_uzMonths[d.month - 1]}';

  (String name, String time, String left) _nextPrayer(DateTime now) {
    final list = PrayerTimesCalculator.calculate(now).toLiveList();
    final curMin = now.hour * 60 + now.minute;
    int parseMin(String hhmm) {
      final parts = hhmm.split(':');
      if (parts.length != 2) return 0;
      return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
    }

    for (final item in list) {
      final tStr = item['t'] ?? '00:00';
      final pMin = parseMin(tStr);
      if (pMin > curMin) {
        final diff = pMin - curMin;
        final h = (diff ~/ 60).toString().padLeft(2, '0');
        final m = (diff % 60).toString().padLeft(2, '0');
        return (item['n'] ?? '', tStr, '$h:$m qoldi');
      }
    }
    // Ertangi Bomdod
    final first = list.first;
    final tStr = first['t'] ?? '05:00';
    final diff = (24 * 60 - curMin) + parseMin(tStr);
    final h = (diff ~/ 60).toString().padLeft(2, '0');
    final m = (diff % 60).toString().padLeft(2, '0');
    return (first['n'] ?? 'Bomdod', tStr, '$h:$m qoldi');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hadith = _todayHadith();
    final dateText = '${HijriDate.fromGregorian(_now).formatUz()}  •  ${_gregorianShort(_now)}';
    final next = _nextPrayer(_now);
    final notifier = ref.read(navProvider.notifier);

    return Stack(
      children: [
        // Nozik Madina arkasi silueti
        Positioned(
          top: -8,
          left: 0,
          right: 0,
          height: 180,
          child: IgnorePointer(
            child: CustomPaint(
              painter: _MadinahArchPainter(
                (dark ? t.gold : t.ac).withValues(alpha: dark ? 0.08 : 0.06),
              ),
            ),
          ),
        ),
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 108),
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: t.card.withValues(alpha: dark ? 0.85 : 0.94),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: t.bd),
                ),
                child: Text(
                  dateText,
                  style: TextStyle(
                    color: dark ? t.mu : t.tx,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _HadithCard(tokens: t, hadith: hadith),
            const SizedBox(height: 12),
            _NextPrayerCard(
              name: next.$1,
              time: next.$2,
              countdown: next.$3,
              onTap: () => notifier.openApp(MiniApp.acts),
            ),
            const SizedBox(height: 14),
            _QuickActionsRow(
              onDaloil: () => notifier.openApp(MiniApp.mut),
              onZikr: () => notifier.openApp(MiniApp.zikr),
              onDates: () => notifier.openApp(MiniApp.dates),
              onTables: () => notifier.openApp(MiniApp.tables),
            ),
          ],
        ),
      ],
    );
  }
}

class _HadithCard extends StatelessWidget {
  final AppTokens tokens;
  final HadithItem hadith;
  const _HadithCard({required this.tokens, required this.hadith});

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final arabicColor = dark ? const Color(0xFFF4E8C1) : t.ac;
    final goldBorder = t.gold.withValues(alpha: dark ? 0.45 : 0.48);

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF123429), Color(0xFF091E18)]
              : const [Color(0xFFFFFFFF), Color(0xFFECF4EF)],
        ),
        borderRadius: BorderRadius.circular(t.radius),
        border: Border.all(color: t.ac.withValues(alpha: dark ? 0.55 : 0.35)),
        boxShadow: t.cardShadow,
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(t.radius - 5),
          border: Border.all(color: goldBorder, width: 1.1),
        ),
        child: CustomPaint(
          painter: _GirihPainter(
            (dark ? t.gold : t.ac).withValues(alpha: dark ? 0.06 : 0.06),
          ),
          child: Stack(
            children: [
              Positioned(top: 0, left: 0, child: _CornerMark(color: t.gold)),
              Positioned(top: 0, right: 0, child: Transform.flip(flipX: true, child: _CornerMark(color: t.gold))),
              Positioned(bottom: 0, left: 0, child: Transform.flip(flipY: true, child: _CornerMark(color: t.gold))),
              Positioned(
                bottom: 0,
                right: 0,
                child: Transform.flip(flipX: true, flipY: true, child: _CornerMark(color: t.gold)),
              ),
              Column(
                children: [
                  _GreenDomeMark(domeColor: t.ac, goldColor: t.gold),
                  const SizedBox(height: 8),
                  Text(
                    hadith.arabic,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: 'AmiriQuran',
                      color: arabicColor,
                      fontSize: 19.5,
                      height: 1.75,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: Divider(color: goldBorder, thickness: 1)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Transform.rotate(
                          angle: 0.785398,
                          child: Container(
                            width: 6.5,
                            height: 6.5,
                            color: t.gold,
                          ),
                        ),
                      ),
                      Expanded(child: Divider(color: goldBorder, thickness: 1)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    hadith.translation,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: t.tx,
                      fontSize: 13.2,
                      height: 1.48,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: t.wsel,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: t.ac.withValues(alpha: 0.22)),
                    ),
                    child: Text(
                      hadith.source,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: dark ? t.gold : t.ac,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NextPrayerCard extends StatelessWidget {
  final String name;
  final String time;
  final String countdown;
  final VoidCallback onTap;

  const _NextPrayerCard({
    required this.name,
    required this.time,
    required this.countdown,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? const [Color(0xFF123B2D), Color(0xFF0B251C)]
                  : const [Color(0xFF0E6245), Color(0xFF094732)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: t.gold.withValues(alpha: dark ? 0.32 : 0.18)),
            boxShadow: t.cardShadow,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Keyingi namoz: $name',
                      style: const TextStyle(
                        color: Color(0xFFD5EBE1),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      time,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: t.gold,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  countdown,
                  style: const TextStyle(
                    color: Color(0xFF182822),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionsRow extends StatelessWidget {
  final VoidCallback onDaloil;
  final VoidCallback onZikr;
  final VoidCallback onDates;
  final VoidCallback onTables;

  const _QuickActionsRow({
    required this.onDaloil,
    required this.onZikr,
    required this.onDates,
    required this.onTables,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget item(MadeenaGlyph glyph, String label, VoidCallback onTap) {
      return Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: t.wsel,
                    shape: BoxShape.circle,
                    border: Border.all(color: t.ac.withValues(alpha: 0.16)),
                  ),
                  alignment: Alignment.center,
                  child: MadeenaIcon(glyph, size: 24),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.tx,
                    fontSize: 11.8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        item(MadeenaGlyph.daloil, 'Daloil', onDaloil),
        item(MadeenaGlyph.zikr, 'Zikr', onZikr),
        item(MadeenaGlyph.dates, 'Sanalar', onDates),
        item(MadeenaGlyph.tables, 'Jadvallar', onTables),
      ],
    );
  }
}

/// Yashil Gumbaz kichik ramzi (Hadis kartasi tepasida).
class _GreenDomeMark extends StatelessWidget {
  final Color domeColor;
  final Color goldColor;
  const _GreenDomeMark({required this.domeColor, required this.goldColor});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 28,
      height: 24,
      child: CustomPaint(
        painter: _GreenDomePainter(domeColor: domeColor, goldColor: goldColor),
      ),
    );
  }
}

class _GreenDomePainter extends CustomPainter {
  final Color domeColor;
  final Color goldColor;
  const _GreenDomePainter({required this.domeColor, required this.goldColor});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final base = Path()
      ..moveTo(cx - 9, 21)
      ..lineTo(cx - 9, 17)
      ..lineTo(cx + 9, 17)
      ..lineTo(cx + 9, 21)
      ..close();
    final dome = Path()
      ..moveTo(cx - 8, 17)
      ..quadraticBezierTo(cx - 8, 9.5, cx, 6)
      ..quadraticBezierTo(cx + 8, 9.5, cx + 8, 17)
      ..close();
    canvas.drawPath(base, Paint()..color = domeColor.withValues(alpha: 0.72));
    canvas.drawPath(dome, Paint()..color = domeColor);
    canvas.drawLine(
      Offset(cx - 9, 17),
      Offset(cx + 9, 17),
      Paint()
        ..color = goldColor
        ..strokeWidth = 1.2,
    );
    canvas.drawCircle(Offset(cx, 4.2), 1.5, Paint()..color = goldColor);
  }

  @override
  bool shouldRepaint(_GreenDomePainter old) => old.domeColor != domeColor || old.goldColor != goldColor;
}

/// Sarlavha ortidagi nozik Madina arkasi silueti.
class _MadinahArchPainter extends CustomPainter {
  final Color color;
  const _MadinahArchPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    final cx = size.width / 2;
    final path = Path()
      ..moveTo(cx - 120, size.height)
      ..lineTo(cx - 120, 72)
      ..quadraticBezierTo(cx - 116, 18, cx, 8)
      ..quadraticBezierTo(cx + 116, 18, cx + 120, 72)
      ..lineTo(cx + 120, size.height);
    canvas.drawPath(path, p);
    final inner = Path()
      ..moveTo(cx - 102, size.height)
      ..lineTo(cx - 102, 76)
      ..quadraticBezierTo(cx - 98, 30, cx, 22)
      ..quadraticBezierTo(cx + 98, 30, cx + 102, 76)
      ..lineTo(cx + 102, size.height);
    canvas.drawPath(inner, p..strokeWidth = 1.1);
  }

  @override
  bool shouldRepaint(_MadinahArchPainter old) => old.color != color;
}

/// Nozik sakkiz qirrali girih naqshi.
class _GirihPainter extends CustomPainter {
  final Color color;
  const _GirihPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..color = color;
    const step = 44.0, r = 15.0;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var y = step / 2; y < size.height + r; y += step) {
      for (var x = step / 2; x < size.width + r; x += step) {
        final square = Rect.fromCircle(center: Offset.zero, radius: r);
        canvas.save();
        canvas.translate(x, y);
        canvas.drawRect(square, p);
        canvas.rotate(0.785398);
        canvas.drawRect(square, p);
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GirihPainter old) => old.color != color;
}

class _CornerMark extends StatelessWidget {
  final Color color;
  const _CornerMark({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: color, width: 1.5),
          left: BorderSide(color: color, width: 1.5),
        ),
      ),
    );
  }
}
