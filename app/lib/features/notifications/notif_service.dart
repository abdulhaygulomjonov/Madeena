import '../../core/models/keys.dart';
import '../../core/utils/perf.dart';
import '../../core/models/date_item.dart';
import '../../core/app_log.dart';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/storage/unified_store.dart';
import '../../core/utils/prayer_times.dart';
import '../home/home_screen.dart';
import '../timeblock/time_block_logic.dart';
import 'memo_store.dart';

/// Bridges Flutter reminders and prayer live-notifications to Android native notifications (`Notif`, `Live`, `Store`).
class NotifService {
  final NativeChannel _native;
  final UnifiedStore _store;
  final PrefsStore _prefs;

  NotifService(this._native, this._store, this._prefs);

  Future<String> syncLivePrayerNotification({bool? enableOverride}) async {
    final enabled = enableOverride ?? _prefs.getBool('live-notif-on', defaultValue: true);
    if (enableOverride != null) {
      await _prefs.setBool('live-notif-on', enabled);
    }
    final now = DateTime.now();
    final pt = PrayerTimesCalculator.calculate(now);
    // Bugun + keyingi 29 kun: native tomon yarim tundan keyin ilovani ochmasdan ham to'g'ri kun vaqtini oladi.
    final days = <String, Object?>{};
    for (var k = 0; k < 30; k++) {
      final day = DateTime(now.year, now.month, now.day + k);
      final key = '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
      days[key] = PrayerTimesCalculator.calculate(day).toLiveList();
    }
    final payload = jsonEncode({
      K.on: enabled ? 1 : 0,
      K.times: pt.toLiveList(),
      K.days: days,
    });
    return (await _native.liveSync(payload)) ?? 'off';
  }

  String? _lastSynced;

  Future<void> syncAllNotifications() => Perf.op('syncAllNotifications', () => _syncAllNotifications());

  Future<void> _syncAllNotifications() async {
    final now = DateTime.now();
    final list = <Map<String, Object?>>[];

    await _store.ensureLoaded();

    // 1. Sana eslatmalari (asosiy ma'lumotdan: data['dates'])
    for (final item in DateItem.listFrom(_store.getData('dates'))) {
      final fireAt = item.reminderAt;
      if (fireAt == null || !fireAt.isAfter(now)) continue;
      list.add({
        K.id: 'date_${item.rawId}',
        K.ts: fireAt.millisecondsSinceEpoch,
        K.ch: 'dates',
        K.title: item.title,
        K.body: item.remindDays == 0 ? 'Bugun' : '${item.remindDays} kun qoldi',
      });
    }

    // 2. Vazifa eslatmalari: Vazifalar va Timeline uchun yagona manba (`home-timeline`).
    //    Bugundan 30 kungacha, takrorlanishini hisobga olib; bugun bajarilganlari o'tkazib yuboriladi.
    try {
      final raw = _prefs.getString('home-timeline');
      if (raw != null && raw.isNotEmpty) {
        final items = (jsonDecode(raw) as List)
            .whereType<Map>()
            .map((e) => TimelineItem.fromJson(e.cast<String, Object?>()));
        for (final it in items) {
          if (it.isPrayer || it.rem < 0) continue;
          final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(it.subtitle);
          if (m == null) continue;
          for (var k = 0; k <= 30; k++) {
            final day = DateTime(now.year, now.month, now.day + k);
            if (!it.runsOn(day)) continue;
            if (k == 0 && it.done) continue;
            final fireAt = DateTime(day.year, day.month, day.day, int.parse(m.group(1)!), int.parse(m.group(2)!))
                .subtract(Duration(minutes: it.rem));
            if (!fireAt.isAfter(now)) continue;
            final end = it.endTime;
            list.add({
              K.id: 'tl_${it.id}_${TimelineItem.isoDay(day)}',
              K.ts: fireAt.millisecondsSinceEpoch,
              K.ch: 'tasks',
              K.title: it.title,
              K.body: it.rem == 0
                  ? 'Vaqti bo\'ldi · ${it.subtitle}${end.isEmpty ? '' : '–$end'}'
                  : '${it.rem} daqiqadan so\'ng · ${it.subtitle}${end.isEmpty ? '' : '–$end'}',
            });
          }
        }
      }
    } catch (err, stack) { AppLog.error(err, stack); }

    // 2b. Time block eslatmalari (bugundan 30 kungacha, takrorlanishi hisobga olinadi).
    try {
      await _store.ensureLoaded();
      for (final r in blockReminders(_store.data, now, days: 30)) {
        list.add({
          K.id: r.id,
          K.ts: r.at.millisecondsSinceEpoch,
          K.ch: 'tasks',
          K.title: r.title,
          K.body: r.body,
        });
      }
    } catch (err, stack) { AppLog.error(err, stack); }

    // 3. Maxsus bildirishnoma: yozilgan matn belgilangan vaqtlarda har kuni (30 kun oldinga).
    try {
      final memos = <Map<String, Object?>>[];
      for (final m in MemoStore(_prefs).load()) {
        if (!m.on || m.text.trim().isEmpty) continue;
        for (final tm in m.times) {
          final q = tm.split(':');
          for (var d = 0; d < 30; d++) {
            final at = DateTime(now.year, now.month, now.day + d, int.parse(q[0]), int.parse(q[1]));
            if (!at.isAfter(now)) continue;
            memos.add({
              K.id: 'mm${m.id}_${q[0]}${q[1]}_${at.year}-${at.month}-${at.day}',
              K.ts: at.millisecondsSinceEpoch,
              K.ch: 'memo',
              K.title: 'Eslatma',
              K.body: m.text.trim(),
            });
          }
        }
      }
      memos.sort((a, b) => (a[K.ts] as int).compareTo(b[K.ts] as int));
      list.addAll(memos.take(3000));
    } catch (err, stack) { AppLog.error(err, stack); }

    // 4. Namoz vaqti bildirishnomalari: besh vaqt namoz, 60 kun oldinga (sozlamalardan o'chirish mumkin).
    try {
      if (_prefs.getBool('prayer-notif-on', defaultValue: true)) {
        const names = {K.fajr: 'Bomdod', K.dhuhr: 'Peshin', K.asr: 'Asr', K.maghrib: 'Shom', K.isha: 'Xufton'};
        for (var k = 0; k < 60; k++) {
          final day = DateTime(now.year, now.month, now.day + k);
          final pt = PrayerTimesCalculator.calculate(day);
          final times = {K.fajr: pt.fajr, K.dhuhr: pt.dhuhr, K.asr: pt.asr, K.maghrib: pt.maghrib, K.isha: pt.isha};
          for (final e in times.entries) {
            final q = e.value.split(':');
            final at = DateTime(day.year, day.month, day.day, int.parse(q[0]), int.parse(q[1]));
            if (!at.isAfter(now)) continue;
            list.add({
              K.id: 'pr_${e.key}_${day.year}-${day.month}-${day.day}',
              K.ts: at.millisecondsSinceEpoch,
              K.ch: 'prayer',
              K.title: '${names[e.key]} namozi vaqti',
              K.body: 'Soat ${e.value}',
            });
          }
        }
      }
    } catch (err, stack) { AppLog.error(err, stack); }

    // Native tomon ro'yxatni tartib bo'yicha rejalaydi: eng yaqinlari birinchi.
    list.sort((a, b) => (a[K.ts] as int).compareTo(b[K.ts] as int));
    final json = jsonEncode(list.take(4000).toList());
    if (json == _lastSynced) return;
    // Native rejalay olmasa yodda saqlanmaydi: keyingi chaqiruv qayta yuboradi.
    if (await _native.notifSync(json)) _lastSynced = json;
  }

  Future<bool> sendTestNotification() => _native.notifTest();
}

/// Android 12+: aniq budilnik ruxsati bormi.
final exactAlarmProvider = FutureProvider<bool>((ref) => ref.watch(nativeChannelProvider).exactOk());

final notifServiceProvider = Provider<NotifService>((ref) {
  return NotifService(
    ref.watch(nativeChannelProvider),
    ref.watch(unifiedStoreProvider),
    ref.watch(prefsStoreProvider),
  );
});
