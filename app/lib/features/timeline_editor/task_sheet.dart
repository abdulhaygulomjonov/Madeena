import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/utils/hijri_date.dart';
import '../../core/widgets/modal_sheet.dart';
import '../home/home_screen.dart';
import '../../app/l10n/strings_ui.dart';

/// Vazifalar va Timeline uchun YAGONA qo'shish / tahrirlash oynasi.
/// Saqlangan vazifa `homeTimelineProvider`ga yoziladi — shuning uchun u bir vaqtda
/// Vazifalar bo'limida, Timeline'da, vidjetda va qulflash ekranida chiqadi.
const List<String> kDayNames = ['Du', 'Se', 'Ch', 'Pa', 'Ju', 'Sh', 'Ya'];
const List<int> _durOpts = [0, 15, 30, 45, 60, 90, 120];
const List<int> _remOpts = [-1, 0, 5, 10, 15, 30, 60];
const List<String> _months = [
  'Yanvar', 'Fevral', 'Mart', 'Aprel', 'May', 'Iyun',
  'Iyul', 'Avgust', 'Sentabr', 'Oktabr', 'Noyabr', 'Dekabr',
];

String durLabel(int m) {
  if (m <= 0) return 'Yo’q';
  if (m < 60) return '$m daq';
  final h = m ~/ 60, r = m % 60;
  return r == 0 ? '$h soat' : '$h s $r daq';
}

String remLabel(int m) => switch (m) {
      < 0 => 'Yo’q',
      0 => 'Vaqtida',
      _ => '$m daq oldin',
    };

String _fmtDate(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  return '${d.day} ${_months[d.month - 1].toLowerCase()}';
}

/// Vazifa ostidagi qisqa matn: vaqt–tugash · takror · eslatma.
String taskMeta(TimelineItem it) {
  final end = it.endTime;
  return <String>[
    if (it.subtitle.isNotEmpty) end.isEmpty ? it.subtitle : '${it.subtitle}–$end',
    if (it.subtitle.isEmpty && it.dur > 0) durLabel(it.dur),
    if (it.date.isNotEmpty) _fmtDate(it.date),
    if (it.date.isEmpty && it.days.isNotEmpty) [for (final d in it.days) kDayNames[d - 1]].join(' '),
    if (it.date.isEmpty && it.mdays.isNotEmpty) 'Milodiy: ${it.mdays.join(', ')}',
    if (it.date.isEmpty && it.hmdays.isNotEmpty) 'Hijriy: ${it.hmdays.join(', ')}',
    if (it.date.isEmpty && it.days.isEmpty && it.mdays.isEmpty && it.hmdays.isEmpty && !it.isPrayer) 'Har kuni',
    if (it.rem >= 0 && it.subtitle.isNotEmpty) '🔔 ${remLabel(it.rem)}',
  ].join(' · ');
}

Future<void> showTaskSheet(
  BuildContext context,
  WidgetRef ref, {
  TimelineItem? edit,
  String? section,
  String? title,
  bool defaultOnce = false,
  String? onceDate,
}) {
  final t = context.tokens;
  final ctrl = TextEditingController(text: edit?.title ?? title ?? '');
  var sec = edit?.section ?? section ?? 'before_fajr';
  var time = edit?.subtitle ?? '';
  var dur = edit?.dur ?? 0;
  var rem = edit?.rem ?? -1;
  var days = <int>[...(edit?.days ?? const <int>[])];
  var mdays = <int>[...(edit?.mdays ?? const <int>[])];
  var hmdays = <int>[...(edit?.hmdays ?? const <int>[])];
  // Oy kunlari: false — milodiy, true — hijriy.
  var hijriTab = mdays.isEmpty && hmdays.isNotEmpty;
  final now = DateTime.now();
  final hNow = HijriDate.fromGregorian(now);
  final hLen = HijriDate.monthLength(hNow.year, hNow.month);
  // 0: bir marta, 1: har kuni, 2: hafta kunlari, 3: oy kunlari
  var mode = edit != null
      ? (edit.date.isNotEmpty ? 0 : (edit.days.isNotEmpty ? 2 : (edit.mdays.isNotEmpty || edit.hmdays.isNotEmpty ? 3 : 1)))
      : (defaultOnce ? 0 : 1);
  var date = edit?.date.isNotEmpty == true ? edit!.date : (onceDate ?? TimelineItem.isoDay(now));
  final monthDays = DateTime(now.year, now.month + 1, 0).day;

  String fmt(TimeOfDay x) => '${x.hour.toString().padLeft(2, '0')}:${x.minute.toString().padLeft(2, '0')}';

  Widget label(String s) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text(s, style: TextStyle(color: t.mu, fontSize: 12.5, fontWeight: FontWeight.w700)),
      );

  Widget chip(String text, bool sel, VoidCallback onTap, {bool compact = false}) => ChoiceChip(
        label: compact ? SizedBox(width: 22, child: Center(child: Text(text))) : Text(text),
        selected: sel,
        showCheckmark: false,
        visualDensity: compact ? VisualDensity.compact : null,
        padding: compact ? const EdgeInsets.symmetric(horizontal: 2) : null,
        selectedColor: t.ac,
        backgroundColor: t.bg,
        side: BorderSide(color: sel ? Colors.transparent : t.bd),
        labelStyle: TextStyle(color: sel ? t.onAc : t.tx, fontWeight: FontWeight.w700, fontSize: compact ? 13 : 13.5),
        onSelected: (_) => onTap(),
      );

  return showAppModal(
    context: context,
    title: edit == null ? 'Yangi vazifa' : 'Vazifani tahrirlash',
    flexChild: true,
    child: StatefulBuilder(
      builder: (ctx, setS) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: ctrl,
                    autofocus: edit == null && (title ?? '').isEmpty,
                    style: TextStyle(color: t.tx),
                    decoration: InputDecoration(
                      hintText: UiStr.sVazifaNomi,
                      hintStyle: TextStyle(color: t.mu),
                      filled: true,
                      fillColor: t.bg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: t.bd),
                      ),
                    ),
                  ),
                  label('Bo‘lim'),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final s in kPrayerSections) chip(s.$2, sec == s.$1, () => setS(() => sec = s.$1)),
                  ]),

                  // ---- Vaqt ----
                  label('Vaqt'),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.schedule_rounded, size: 18),
                        label: Text(time.isEmpty ? 'Boshlanish vaqti (ixtiyoriy)' : time),
                        onPressed: () async {
                          final p = await showTimePicker(
                            context: ctx,
                            initialTime: time.isEmpty
                                ? TimeOfDay.now()
                                : TimeOfDay(
                                    hour: int.tryParse(time.split(':')[0]) ?? 0,
                                    minute: int.tryParse(time.split(':')[1]) ?? 0),
                          );
                          if (p != null) setS(() => time = fmt(p));
                        },
                      ),
                    ),
                    if (time.isNotEmpty)
                      IconButton(tooltip: UiStr.sYopish, 
                        icon: Icon(Icons.close_rounded, color: t.mu),
                        onPressed: () => setS(() {
                          time = '';
                          rem = -1;
                        }),
                      ),
                  ]),

                  // ---- Davomiylik ----
                  label('Davomiylik'),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final m in _durOpts) chip(durLabel(m), dur == m, () => setS(() => dur = m)),
                    chip(
                      _durOpts.contains(dur) ? 'Boshqa…' : durLabel(dur),
                      !_durOpts.contains(dur),
                      () async {
                        final c = TextEditingController(text: _durOpts.contains(dur) ? '' : '$dur');
                        int? v;
                        try {
                          v = await showDialog<int>(
                            context: ctx,
                            builder: (dc) => AlertDialog(
                              title: const Text(UiStr.sDavomiylikDaqiqa),
                              content: TextField(controller: c, autofocus: true, keyboardType: TextInputType.number),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(dc), child: const Text(UiStr.sBekor)),
                                FilledButton(
                                  onPressed: () => Navigator.pop(dc, int.tryParse(c.text.trim())),
                                  child: const Text(UiStr.sOk),
                                ),
                              ],
                            ),
                          );
                        } finally {
                          c.dispose();
                        }
                        final picked = v;
                        if (picked != null && picked >= 0 && picked <= 24 * 60) setS(() => dur = picked);
                      },
                    ),
                  ]),

                  // ---- Takrorlanish ----
                  label('Takrorlanish'),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    chip('Bir marta', mode == 0, () => setS(() => mode = 0)),
                    chip('Har kuni', mode == 1, () => setS(() => mode = 1)),
                    chip('Hafta kunlari', mode == 2, () => setS(() => mode = 2)),
                    chip('Oy kunlari', mode == 3, () => setS(() => mode = 3)),
                  ]),
                  const SizedBox(height: 8),
                  if (mode == 0)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.event_rounded, size: 18),
                      label: Text(date == TimelineItem.isoDay(now) ? 'Bugun · ${_fmtDate(date)}' : _fmtDate(date)),
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: ctx,
                          initialDate: DateTime.tryParse(date) ?? now,
                          firstDate: DateTime(now.year, now.month, now.day),
                          lastDate: DateTime(now.year + 5),
                        );
                        if (d != null) setS(() => date = TimelineItem.isoDay(d));
                      },
                    ),
                  if (mode == 2)
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      for (var d = 1; d <= 7; d++)
                        chip(kDayNames[d - 1], days.contains(d), () => setS(() {
                              days = days.contains(d) ? ([...days]..remove(d)) : ([...days, d]..sort());
                            })),
                    ]),
                  if (mode == 3) ...[
                    // Milodiy / Hijriy bo'limlari: ikkalasida ham kun tanlash mumkin.
                    Row(children: [
                      Expanded(
                        child: chip('Milodiy${mdays.isEmpty ? '' : ' · ${mdays.length}'}', !hijriTab,
                            () => setS(() => hijriTab = false)),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: chip('Hijriy${hmdays.isEmpty ? '' : ' · ${hmdays.length}'}', hijriTab,
                            () => setS(() => hijriTab = true)),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    Text(
                      hijriTab
                          ? '${HijriDate.monthName(hNow.month)} ${hNow.year} ($hLen kun) · bugun ${hNow.day}-kun'
                          : '${_months[now.month - 1]} ${now.year} ($monthDays kun) · bugun ${now.day}-kun',
                      style: TextStyle(color: t.mu, fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    if (!hijriTab)
                      Wrap(spacing: 6, runSpacing: 2, children: [
                        for (var d = 1; d <= 31; d++)
                          if (d <= monthDays || mdays.contains(d))
                            chip('$d', mdays.contains(d), () => setS(() {
                                  mdays = mdays.contains(d) ? ([...mdays]..remove(d)) : ([...mdays, d]..sort());
                                }), compact: true),
                      ])
                    else
                      Wrap(spacing: 6, runSpacing: 2, children: [
                        // Hijriy oy 29 yoki 30 kun; 30-kun tanlangan bo'lsa yo'qolib qolmasin.
                        for (var d = 1; d <= 30; d++)
                          if (d <= hLen || hmdays.contains(d))
                            chip('$d', hmdays.contains(d), () => setS(() {
                                  hmdays = hmdays.contains(d) ? ([...hmdays]..remove(d)) : ([...hmdays, d]..sort());
                                }), compact: true),
                      ]),
                    if (hijriTab && hLen == 29)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(UiStr.sBuOy29Kun,
                            style: TextStyle(color: t.mu, fontSize: 12)),
                      ),
                  ],

                  // ---- Eslatma ----
                  label('Eslatma'),
                  if (time.isEmpty)
                    Text(UiStr.sEslatmaQoyishUchunAvval,
                        style: TextStyle(color: t.mu, fontSize: 12.5))
                  else
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final m in _remOpts) chip(remLabel(m), rem == m, () => setS(() => rem = m)),
                    ]),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: t.ac,
              foregroundColor: t.onAc,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: () async {
              final text = ctrl.text.trim();
              if (text.isEmpty) return;
              final n = ref.read(homeTimelineProvider.notifier);
              final dd = mode == 2 && days.length < 7 ? days : const <int>[];
              final md = mode == 3 ? mdays : const <int>[];
              final hmd = mode == 3 ? hmdays : const <int>[];
              final dt = mode == 0 ? date : '';
              final r = time.isEmpty ? -1 : rem;
              if (edit == null) {
                await n.add(section: sec, title: text, time: time, days: dd, mdays: md, hmdays: hmd, dur: dur, rem: r, date: dt);
              } else {
                await n.edit(edit.id, section: sec, title: text, time: time, days: dd, mdays: md, hmdays: hmd, dur: dur, rem: r, date: dt);
              }
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text(UiStr.sSaqlash, style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    ),
  ).whenComplete(ctrl.dispose);
}
