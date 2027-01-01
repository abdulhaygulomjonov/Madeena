// Fokus: bosh qism, Daraxtlar / Orollar / Bog', taymer ko'rinishi.
import '../../core/models/keys.dart';
import '../../app/theme/app_colors.dart';
import '../../core/widgets/tappable.dart';
import '../../app/l10n/strings_uz.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import 'focus_data.dart';
import 'focus_shop.dart';
import 'focus_store.dart';
import 'focus_widgets.dart';
import '../../app/l10n/strings_ui.dart';

part 'focus_island_picker.dart';
part 'focus_garden_island.dart';
part 'focus_controls.dart';
part 'focus_setup_view.dart';
part 'focus_sections.dart';
part 'focus_timer_view.dart';
part 'focus_event_host.dart';

class FocusScreen extends ConsumerStatefulWidget {
  const FocusScreen({super.key});

  @override
  ConsumerState<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends ConsumerState<FocusScreen> {
  String _period = 'd';

  FocusStore get f => ref.read(focusProvider);

  @override
  Widget build(BuildContext context) {
    final f = ref.watch(focusProvider);
    if (f.timerOpen) {
      if (f.run == null) return _timerView(f);
      return ValueListenableBuilder<int>(
        valueListenable: f.ticks,
        builder: (_, __, ___) => _timerView(f),
      );
    }
    return f.section != null ? _sectionView(f) : _home(f);
  }

  // ================= Bosh qism =================
  Widget _home(FocusStore f) {
    final isl = kFocusIslands[f.island];
    final width = MediaQuery.sizeOf(context).width;
    final navPad = MediaQuery.paddingOf(context).bottom;

    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 130 + navPad),
          children: [
            if (f.run != null) _liveCard(f),
            Row(children: [
              _tile('daraxtlar', 'Daraxtlar', 't'),
              const SizedBox(width: 10),
              _tile('orollar', 'Orollar', 'i'),
              const SizedBox(width: 10),
              _tile('bog', 'Bog’', 'g'),
            ]),
            const SizedBox(height: 42),
            Center(
              child: SizedBox(
                width: min(270.0, width * .72),
                child: IslandScene(island: isl, character: f.character),
              ),
            ),
            const SizedBox(height: 26),
            Center(
              child: Tappable(
                onTap: () {
                  if (f.run != null) {
                    f.openRun();
                  } else {
                    f.openSection('s');
                  }
                },
                child: Container(
                  width: min(340.0, width - 40),
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [isl.c1, isl.c2]),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: const [BoxShadow(color: AppColors.c59000000, blurRadius: 14, offset: Offset(0, 4))],
                  ),
                  child: Text(
                    f.run != null ? 'Davom etish' : 'Boshlash',
                    style: TextStyle(color: isl.onBtn, fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 22),
            _weeklyCard(f),
          ],
        ),
      ],
    );
  }

  /// Bosh ekrandagi "Bugun" va haftalik fokus kartasi.
  Widget _weeklyCard(FocusStore f) {
    final t = context.tokens;
    final now = DateTime.now();
    final week = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i, 12)];
    final weekMin = [for (final d in week) f.minutesOn(d)];
    final mx = weekMin.fold<int>(60, (a, b) => max(a, b));
    const wd = ['Du', 'Se', 'Ch', 'Pa', 'Ju', 'Sh', 'Ya'];
    final today = f.todayMinutes;
    final weekTotal = weekMin.fold<int>(0, (a, b) => a + b);
    String short(int m) => m == 0 ? '–' : (m >= 60 ? '${m ~/ 60}s${m % 60 == 0 ? '' : ' ${m % 60}d'}' : '${m}d');
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(UiStr.sBugun, style: TextStyle(color: t.mu, fontSize: 13, fontWeight: FontWeight.w700)),
      const SizedBox(height: 2),
      // Tor ekran yoki katta shriftda ikkinchi yozuv pastki qatorga o'tadi.
      Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.end, children: [
        Text(today == 0 ? '0 daq' : fmtMinutes(today),
            style: TextStyle(color: t.ac, fontSize: 30, fontWeight: FontWeight.w800)),
        Text('$today daqiqa · ${(today / 6).round() / 10} soat fokus', style: TextStyle(color: t.mu, fontSize: 13)),
      ]),
      const SizedBox(height: 14),
      SizedBox(
        width: double.infinity,
        child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: 10, children: [
          Text(UiStr.sHaftalikFokus, style: TextStyle(color: t.tx, fontWeight: FontWeight.w800)),
          Text('Jami: ${fmtMinutes(weekTotal)}', style: TextStyle(color: t.ac, fontWeight: FontWeight.w800, fontSize: 14)),
        ]),
      ),
      const SizedBox(height: 2),
      Text('Oxirgi 7 kun · $weekTotal daqiqa', style: TextStyle(color: t.mu, fontSize: 12)),
      const SizedBox(height: 8),
      SizedBox(
        height: 118,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(short(weekMin[i]),
                        style: TextStyle(
                            color: i == 6 ? t.ac : t.mu, fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(height: 3),
                Container(
                  width: 26,
                  height: max(4.0, weekMin[i] / mx * 70),
                  decoration: BoxDecoration(
                      color: i == 6 ? t.ac : t.hi, borderRadius: BorderRadius.circular(18)),
                ),
                const SizedBox(height: 4),
                Text(wd[week[i].weekday - 1],
                    style: TextStyle(color: i == 6 ? t.tx : t.mu, fontSize: 12, fontWeight: i == 6 ? FontWeight.w800 : FontWeight.w400)),
              ]),
            ),
        ]),
      ),
    ]));
  }

  Widget _tile(String image, String label, String key) {
    final t = context.tokens;
    return Expanded(
      child: AspectRatio(
        aspectRatio: 1,
        child: Tappable(
          onTap: () => f.openSection(key),
          child: Container(
            clipBehavior: Clip.antiAlias,
            foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: t.bd)),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(colors: [AppColors.cFF1D2B44, AppColors.cFF0F1726]),
            ),
            child: Stack(fit: StackFit.expand, children: [
              Image.asset('assets/img/trailer/$image.webp', fit: BoxFit.cover),
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, AppColors.cE0080C14],
                    ),
                  ),
                  child: Text(label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.cFFF1DFCB, fontSize: 13.5, fontWeight: FontWeight.w800)),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _liveCard(FocusStore f) {
    final t = context.tokens;
    return Tappable(
      onTap: () => f.openRun(),
      child: _card(
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(f.isBreak ? 'Tanaffus' : (f.isStopwatch ? 'Sekundomer davom etmoqda' : 'Fokus davom etmoqda'),
                  style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
              Text('${f.task(f.run?.taskId)?.rawName ?? 'Fokus seansi'}', style: TextStyle(color: t.mu, fontSize: 13)),
            ]),
          ),
          ValueListenableBuilder<int>(
            valueListenable: f.ticks,
            builder: (_, __, ___) => Text(f.isStopwatch ? clock(f.shown) : mmss(f.left),
                style: TextStyle(color: t.tx, fontSize: 18, fontWeight: FontWeight.w800)),
          ),
          Icon(Icons.chevron_right, color: t.mu),
        ]),
      ),
    );
  }

  Widget _card(Widget child) {
    final t = context.tokens;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: t.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: t.bd)),
      child: child,
    );
  }

  Widget _head(String a, String b) {
    final t = context.tokens;
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(a, style: TextStyle(color: t.tx, fontWeight: FontWeight.w800, fontSize: 16)),
      Text(b, style: TextStyle(color: t.mu, fontSize: 13)),
    ]);
  }

  Widget _round(String label, VoidCallback? onTap, {double size = 42, bool filled = false, FocusGlyph? glyph}) {
    final t = context.tokens;
    final name = glyph == FocusGlyph.pencil
        ? UiStr.a11yTahrirlash
        : glyph == FocusGlyph.trash
            ? UiStr.a11yOchirish
            : label == '←'
                ? UiStr.a11yOrqaga
                : null;
    return Semantics(
      button: true,
      label: name,
      child: Opacity(
      opacity: onTap == null ? .4 : 1,
      child: Material(
        color: filled ? t.ac : Colors.transparent,
        shape: CircleBorder(side: filled ? BorderSide.none : BorderSide(color: t.bd, width: 1.5)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: ExcludeSemantics(
              excluding: name != null,
              child: Center(
              child: glyph != null
                  ? FocusIcon(glyph, size: 20, color: t.tx)
                  : Text(label,
                      style: TextStyle(color: filled ? t.onAc : t.tx, fontSize: filled ? 24 : 17, fontWeight: FontWeight.w700)),
            ),
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _ctl(VoidCallback onTap, {required String label, required double size, required Widget child, bool filled = false}) {
    final t = context.tokens;
    return Semantics(
      button: true,
      label: label,
      child: Material(
      color: filled ? t.tx : Colors.transparent,
      shape: CircleBorder(side: filled ? BorderSide.none : BorderSide(color: t.bd, width: 2.5)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox.square(dimension: size, child: Center(child: child)),
      ),
      ),
    );
  }

  void _confirmDelete(String id, String name) {
    showFocusDialog<void>(context, (ctx) {
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Text('“$name” vazifasini o’chirasizmi? Vaqt statistikasi saqlanadi.'),
        FocusButton('O’chirish', onTap: () {
          f.deleteTask(id);
          Navigator.pop(ctx);
        }),
        FocusButton('Bekor qilish', kind: BtnKind.outline, onTap: () => Navigator.pop(ctx)),
      ]);
    });
  }

  void _confirmStop() {
    if (f.isStopwatch) return _confirmStopwatchStop();
    showFocusDialog<void>(context, (ctx) {
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Image.asset(poseAsset(f.character, 3), width: 150),
        dialogTitle('Seansni to’xtatasizmi?'),
        const Text(UiStr.sVazifaYakunlanmasaDaraxtingizO),
        FocusButton('Davom etish', onTap: () => Navigator.pop(ctx)),
        FocusButton('Ha, to’xtatish', kind: BtnKind.outline, onTap: () {
          f.stop();
          Navigator.pop(ctx);
        }),
      ]);
    });
  }

  /// Sekundomerni to'xtatish: kamida 1 daqiqa bo'lsa seans bajarildi hisoblanadi.
  void _confirmStopwatchStop() {
    final enough = f.elapsed >= kStopwatchMinSeconds;
    final mins = f.elapsed ~/ 60;
    showFocusDialog<void>(context, (ctx) {
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Image.asset(poseAsset(f.character, enough ? 7 : 3), width: 150),
        dialogTitle(enough ? 'Seansni yakunlaysizmi?' : 'Seansni to’xtatasizmi?'),
        Text(enough
            ? 'Seans bajarildi hisoblanadi: daraxt bog’ingizga ${fmtMinutes(mins)} bilan qo’shiladi.'
            : '1 daqiqadan qisqa seans bog’ga daraxt qo’shmaydi.'),
        FocusButton('Davom etish', onTap: () => Navigator.pop(ctx)),
        FocusButton(enough ? 'Yakunlash' : 'Ha, to’xtatish', kind: BtnKind.outline, onTap: () {
          f.finishStopwatch();
          Navigator.pop(ctx);
        }),
      ]);
    });
  }
}

