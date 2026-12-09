import '../../core/utils/hijri_date.dart';
import '../../core/utils/prayer_times.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/app_db.dart';
import '../../core/storage/prefs_store.dart';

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

  const TimelineItem({
    required this.id,
    required this.section,
    required this.title,
    this.subtitle = '',
    this.isPrayer = false,
    this.done = false,
    this.days = const [],
    this.mdays = const [],
  });

  /// Shu sanada vazifa jadvalda ko'rinadimi.
  bool runsOn(DateTime d) =>
      isPrayer || (days.isEmpty && mdays.isEmpty) || days.contains(d.weekday) || mdays.contains(d.day);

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
          list = [
            for (final it in list)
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
        state = _sorted(list);
        if (fromDb) await _save();
        return;
      } catch (_) {}
    }
    _day = today;
    state = _sorted([
      TimelineItem(id: 'p_fajr', section: 'fajr', title: 'Bomdod namozi', subtitle: pt.fajr, isPrayer: true),
      TimelineItem(id: 'p_dhuhr', section: 'dhuhr', title: 'Peshin namozi', subtitle: pt.dhuhr, isPrayer: true),
      TimelineItem(id: 'p_asr', section: 'asr', title: 'Asr namozi', subtitle: pt.asr, isPrayer: true),
      TimelineItem(id: 'p_maghrib', section: 'maghrib', title: 'Shom namozi', subtitle: pt.maghrib, isPrayer: true),
      TimelineItem(id: 'p_isha', section: 'isha', title: 'Xufton namozi', subtitle: pt.isha, isPrayer: true),
    ]);
    await _save();
  }

  Future<void> _save() async {
    await _prefs.setString(_key, jsonEncode(state.map((e) => e.toJson()).toList()));
    await _prefs.setString(_dayStoreKey, _dayKey(DateTime.now()));
    await _syncNativeWidget();
  }

  Future<void> toggle(String id) async {
    state = [
      for (final item in state)
        if (item.id == id) item.copyWith(done: !item.done) else item,
    ];
    await _save();
  }

  /// Kun jadvaliga yangi vazifa qo'shadi (tahrirlash ekranidan).
  Future<void> add(
      {required String section,
      required String title,
      String time = '',
      List<int> days = const [],
      List<int> mdays = const []}) async {
    final id = 'c_${DateTime.now().microsecondsSinceEpoch}';
    state = _sorted([
      ...state,
      TimelineItem(id: id, section: section, title: title, subtitle: time, days: days, mdays: mdays),
    ]);
    await _save();
  }

  Future<void> edit(String id,
      {required String section,
      required String title,
      String time = '',
      List<int> days = const [],
      List<int> mdays = const []}) async {
    state = _sorted([
      for (final it in state)
        if (it.id == id && !it.isPrayer) it.copyWith(section: section, title: title, subtitle: time, days: days, mdays: mdays) else it,
    ]);
    await _save();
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
    await _save();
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
          await _save();
          return;
        }
      }
    } catch (_) {}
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
    await _native.tlSync(jsonEncode({
      'd': _dayKey(now),
      'rows': _rowsOf(state, now),
      'next': next,
    }));
  }
}

final homeTimelineProvider =
    StateNotifierProvider<HomeTimelineNotifier, List<TimelineItem>>((ref) {
  return HomeTimelineNotifier(
    ref.watch(appDbProvider),
    ref.watch(prefsStoreProvider),
    ref.watch(nativeChannelProvider),
  );
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final items = ref.watch(homeTimelineProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 4),
          child: Text(
            HijriDate.fromGregorian(DateTime.now()).formatUz(),
            style: TextStyle(color: t.mu, fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ),
        _HadithCard(tokens: t),
        const SizedBox(height: 16),
        ..._buildOrderedSections(context, ref, items),
      ],
    );
  }

  List<Widget> _buildOrderedSections(
    BuildContext context,
    WidgetRef ref,
    List<TimelineItem> items,
  ) {
    final t = context.tokens;
    final widgets = <Widget>[];
    final today = DateTime.now();
    for (final sec in kPrayerSections) {
      // Bosh sahifada namoz kartalari ko'rsatilmaydi (faqat hadis va o'zingiz qo'shgan ishlar)
      final secItems = items.where((i) => i.section == sec.$1 && !i.isPrayer && i.runsOn(today)).toList();
      if (secItems.isEmpty) continue;
      // "Bomdoddan avval" has no header/button per spec.
      if (sec.$1 != 'before_fajr') {
        widgets.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
            child: Text(
              sec.$2,
              style: TextStyle(
                color: t.mu,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
          ),
        );
      }
      for (final it in secItems) {
        widgets.add(
          RepaintBoundary(
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: t.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: t.bd),
                boxShadow: t.cardShadow,
              ),
              child: ListTile(
                onTap: () => ref.read(homeTimelineProvider.notifier).toggle(it.id),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                title: Text(
                  it.title,
                  style: TextStyle(
                    color: it.done ? t.mu : t.tx,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    decoration: it.done ? TextDecoration.lineThrough : null,
                  ),
                ),
                subtitle: it.subtitle.isEmpty
                    ? null
                    : Text(
                        it.subtitle,
                        style: TextStyle(color: t.mu, fontSize: 12.5),
                      ),
                trailing: Icon(
                  it.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  color: it.done ? t.ac : t.mu,
                  size: 26,
                ),
              ),
            ),
          ),
        );
      }
    }
    return widgets;
  }
}

class _HadithCard extends StatelessWidget {
  final AppTokens tokens;
  const _HadithCard({required this.tokens});

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(t.radius),
        border: Border.all(color: t.ac.withValues(alpha: 0.45)),
        boxShadow: t.cardShadow,
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(t.radius - 5),
          border: Border.all(color: t.ac.withValues(alpha: 0.35)),
        ),
        child: Stack(
          children: [
            Positioned(top: 0, left: 0, child: _CornerMark(color: t.ac)),
            Positioned(top: 0, right: 0, child: Transform.flip(flipX: true, child: _CornerMark(color: t.ac))),
            Positioned(bottom: 0, left: 0, child: Transform.flip(flipY: true, child: _CornerMark(color: t.ac))),
            Positioned(
              bottom: 0,
              right: 0,
              child: Transform.flip(flipX: true, flipY: true, child: _CornerMark(color: t.ac)),
            ),
            Column(
              children: [
                const SizedBox(height: 6),
                Text(
                  StringsUz.homeHadithAr,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: 'AmiriQuran',
                    color: t.ac,
                    fontSize: 20,
                    height: 1.75,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: Divider(color: t.bd, thickness: 1)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Transform.rotate(
                        angle: 0.785398,
                        child: Container(
                          width: 7,
                          height: 7,
                          color: t.gold,
                        ),
                      ),
                    ),
                    Expanded(child: Divider(color: t.bd, thickness: 1)),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  StringsUz.homeHadithUz,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: t.tx,
                    fontSize: 13.5,
                    height: 1.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  StringsUz.homeHadithSrc,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: t.gold,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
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
          top: BorderSide(color: color, width: 1.6),
          left: BorderSide(color: color, width: 1.6),
        ),
      ),
    );
  }
}
