// Fokus: bosh qism, Daraxtlar / Orollar / Bog', taymer ko'rinishi.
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
              child: GestureDetector(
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
                    boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 14, offset: Offset(0, 4))],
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
      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text(today == 0 ? '0 daq' : fmtMinutes(today),
            style: TextStyle(color: t.ac, fontSize: 30, fontWeight: FontWeight.w800)),
        const SizedBox(width: 10),
        Text('$today daqiqa · ${(today / 6).round() / 10} soat fokus', style: TextStyle(color: t.mu, fontSize: 13)),
      ]),
      const SizedBox(height: 14),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(UiStr.sHaftalikFokus, style: TextStyle(color: t.tx, fontWeight: FontWeight.w800)),
        Text('Jami: ${fmtMinutes(weekTotal)}', style: TextStyle(color: t.ac, fontWeight: FontWeight.w800, fontSize: 14)),
      ]),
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
                            color: i == 6 ? t.ac : t.mu, fontSize: 11, fontWeight: FontWeight.w700)),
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
        child: GestureDetector(
          onTap: () => f.openSection(key),
          child: Container(
            clipBehavior: Clip.antiAlias,
            foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: t.bd)),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(colors: [Color(0xFF1D2B44), Color(0xFF0F1726)]),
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
                      colors: [Colors.transparent, Color(0xE0080C14)],
                    ),
                  ),
                  child: Text(label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFFF1DFCB), fontSize: 13.5, fontWeight: FontWeight.w800)),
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
    return GestureDetector(
      onTap: () => f.openRun(),
      child: _card(
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(f.isBreak ? 'Tanaffus' : (f.isStopwatch ? 'Sekundomer davom etmoqda' : 'Fokus davom etmoqda'),
                  style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
              Text('${f.task(f.run?['k'] as String?)?['n'] ?? 'Fokus seansi'}', style: TextStyle(color: t.mu, fontSize: 13)),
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
    return Opacity(
      opacity: onTap == null ? .4 : 1,
      child: Material(
        color: filled ? t.ac : Colors.transparent,
        shape: CircleBorder(side: filled ? BorderSide.none : BorderSide(color: t.bd, width: 1.5)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: Center(
              child: glyph != null
                  ? FocusIcon(glyph, size: 20, color: t.tx)
                  : Text(label,
                      style: TextStyle(color: filled ? t.onAc : t.tx, fontSize: filled ? 24 : 17, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _ctl(VoidCallback onTap, {required double size, required Widget child, bool filled = false}) {
    final t = context.tokens;
    return Material(
      color: filled ? t.tx : Colors.transparent,
      shape: CircleBorder(side: filled ? BorderSide.none : BorderSide(color: t.bd, width: 2.5)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox.square(dimension: size, child: Center(child: child)),
      ),
    );
  }

  // ================= Daraxtlar / Orollar / Bog' =================
  Widget _sectionView(FocusStore f) {
    if (f.section == 's') return _SetupView(key: const ValueKey('focus-setup'), onTreeGrid: _treeGrid);
    final t = context.tokens;
    final title = const {'t': 'Daraxtlar', 'i': 'Orollar', 'g': 'Bog’'}[f.section] ?? '';
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 108 + MediaQuery.paddingOf(context).bottom),
      children: [
        Row(children: [
          _round('←', f.back, size: 44),
          const SizedBox(width: 10),
          Text(title, style: TextStyle(color: t.tx, fontSize: 20, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 10),
        if (f.section == 't') _trees(f),
        if (f.section == 'i') _islands(f),
        if (f.section == 'g') ..._garden(f),
      ],
    );
  }

  Widget _treeCell(FocusStore f, int i, int count, {bool selected = false, VoidCallback? onTap}) {
    final t = context.tokens;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.all(4),
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          decoration: BoxDecoration(
            color: t.bg,
            borderRadius: BorderRadius.circular(12),
            border: onTap == null ? null : Border.all(color: selected ? t.ac : t.bd, width: selected ? 2 : 1.5),
          ),
          child: Column(children: [
            Image.asset(treeAsset(i, 10), width: 44, height: 44, cacheWidth: 132),
            Text('$count', style: TextStyle(color: t.ac, fontSize: 16, fontWeight: FontWeight.w800)),
            Text(kTreeNames[i], textAlign: TextAlign.center, maxLines: 2, style: TextStyle(color: t.mu, fontSize: 11)),
          ]),
        ),
      ),
    );
  }

  List<int> _counts(FocusStore f, Iterable<Map<String, dynamic>> list) {
    final c = List.filled(6, 0);
    for (final s in list) {
      c[f.speciesOf(s)]++;
    }
    return c;
  }

  Widget _treeGrid(FocusStore f, List<int> counts, {bool pick = false}) => Column(children: [
        for (var row = 0; row < 2; row++)
          Row(children: [
            for (var i = row * 3; i < row * 3 + 3; i++)
              _treeCell(f, i, counts[i], selected: f.chosenTree == i, onTap: pick ? () => f.setTree(i) : null),
          ]),
      ]);

  Widget _trees(FocusStore f) {
    final t = context.tokens;
    final next = f.nextTree;
    final random = f.chosenTree == null;
    return _card(Column(children: [
      _head('Daraxt tanlang', '${f.sessions.length} ta o’sgan'),
      const SizedBox(height: 8),
      SizedBox.square(
        dimension: min(150.0, MediaQuery.sizeOf(context).width * .42),
        child: GrowingTree(species: next, stage: 10),
      ),
      const SizedBox(height: 6),
      Text(kTreeNames[next], style: TextStyle(color: t.tx, fontSize: 17, fontWeight: FontWeight.w800)),
      Text(random ? 'Hozir tasodifiy — o’zingiz tanlashingiz mumkin' : 'Keyingi seansda shu daraxt o’sadi',
          textAlign: TextAlign.center, style: TextStyle(color: t.mu, fontSize: 13)),
      const SizedBox(height: 8),
      _treeGrid(f, _counts(f, f.sessions), pick: true),
      FocusButton('Tasodifiy daraxt', kind: BtnKind.outline, selected: random, onTap: () => f.setTree(null)),
    ]));
  }

  Widget _islands(FocusStore f) {
    final t = context.tokens;
    final isl = kFocusIslands[f.island];
    return _card(Column(children: [
      _head('Orollar', '${f.island + 1} / ${kFocusIslands.length}'),
      const SizedBox(height: 4),
      SizedBox(
        width: min(196.0, MediaQuery.sizeOf(context).width * .54),
        child: IslandScene(island: isl, character: f.character),
      ),
      const SizedBox(height: 6),
      Text(isl.name, style: TextStyle(color: t.tx, fontSize: 17, fontWeight: FontWeight.w800)),
      Text(isl.en, style: TextStyle(color: t.mu, fontSize: 13)),
      const SizedBox(height: 10),
      _IslandPicker(selected: f.island),
    ]));
  }

  List<Widget> _garden(FocusStore f) {
    final t = context.tokens;
    final now = DateTime.now();
    final from = switch (_period) {
      'd' => DateTime(now.year, now.month, now.day),
      'w' => DateTime(now.year, now.month, now.day - (now.weekday - 1)),
      'm' => DateTime(now.year, now.month),
      'y' => DateTime(now.year),
      _ => DateTime.fromMillisecondsSinceEpoch(0),
    };
    final list = f.sessions.where((s) => (s['t'] as num) >= from.millisecondsSinceEpoch).toList();
    final minutes = list.fold<int>(0, (a, s) => a + (s['m'] as num).toInt());

    Widget stat(String v, String l) => Expanded(
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: t.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: t.bd)),
            child: Column(children: [
              FittedBox(child: Text(v, style: TextStyle(color: t.ac, fontSize: 20, fontWeight: FontWeight.w800))),
              Text(l, textAlign: TextAlign.center, style: TextStyle(color: t.mu, fontSize: 12)),
            ]),
          ),
        );

    return [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        stat(fmtMinutes(f.todayMinutes), 'Bugun'),
        const SizedBox(width: 8),
        stat('${f.streak}', 'Seriya (kun)'),
        const SizedBox(width: 8),
        stat('${(f.totalMinutes / 6).round() / 10}', 'Jami soat'),
      ]),
      _card(Column(children: [
        _head('Bog’', '${list.length} ta daraxt · ${fmtMinutes(minutes)}'),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final p in const [('d', 'Bugun'), ('w', 'Hafta'), ('m', 'Oy'), ('y', 'Yil'), ('a', 'Butun davr')])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FocusChip(p.$2, on: _period == p.$1, onTap: () => setState(() => _period = p.$1)),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        _GardenIsland(
          sessions: list.skip(max(0, list.length - 36)).toList(),
          speciesOf: f.speciesOf,
          taskName: (s) => '${f.task(s['k'] as String?)?['n'] ?? s['kn'] ?? 'Vazifasiz'}',
          onEditNote: (s) async {
            final n = await askNote(context, 'Izoh', initial: '${s['nt'] ?? ''}');
            if (n != null) f.setSessionNote(s, n);
          },
        ),
        if (list.length > 36) Text('+${list.length - 36} ta oldingi daraxt', style: TextStyle(color: t.mu, fontSize: 12)),
        if (list.isEmpty)
          Text(UiStr.sBuDavrdaHaliDaraxt,
              textAlign: TextAlign.center, style: TextStyle(color: t.mu, fontSize: 12))
        else
          _treeGrid(f, _counts(f, list)),
      ])),
    ];
  }

  // ================= Taymer =================
  Widget _timerView(FocusStore f) {
    final t = context.tokens;
    final run = f.run;
    final running = run != null;
    final taskId = run != null ? run['k'] as String? : f.currentTask;
    final task = f.task(taskId);
    final name = '${task?['n'] ?? (running ? 'Fokus seansi' : 'Vazifa')}';
    final seconds = running ? f.shown : (f.stopwatchMode ? 0 : f.len * 60);
    final isl = kFocusIslands[f.island];
    final species = !running
        ? f.nextTree
        : (f.isBreak ? f.lastTree : (run['sp'] as num?)?.toInt() ?? 0);
    final stage = !running ? 1 : (f.isBreak ? 10 : f.stage);

    if (running) return _runView(f, name, species, stage, seconds);

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 108 + MediaQuery.paddingOf(context).bottom),
      children: [
        Row(children: [
          _round('←', f.back),
          const SizedBox(width: 10),
          Expanded(
            child: Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: t.tx, fontSize: 20, fontWeight: FontWeight.w800)),
          ),
          if (task != null) ...[
            _round('', glyph: FocusGlyph.pencil, () async {
              final n = await askText(context, 'Vazifa nomi', 'Saqlash', initial: '${task['n']}');
              if (n != null) f.renameTask(taskId!, n);
            }),
            const SizedBox(width: 8),
            _round('', running ? null : () => _confirmDelete(taskId!, name), glyph: FocusGlyph.trash),
          ],
        ]),
        if (!running) ...[
          const SizedBox(height: 10),
          Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: _lengthChips(f)),
          const SizedBox(height: 10),
          _IslandPicker(selected: f.island),
        ],
        const SizedBox(height: 10),
        Center(
          child: TimerRing(
            size: min(340.0, MediaQuery.sizeOf(context).width * .86),
            progress: f.progress,
            child: IslandScene(island: isl, character: f.character, treeSpecies: species, treeStage: stage),
          ),
        ),
        const SizedBox(height: 20),
        Text(clock(seconds),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: t.tx,
              fontSize: 66,
              height: 1,
              fontWeight: FontWeight.w800,
              letterSpacing: -3,
              fontFeatures: const [FontFeature.tabularFigures()],
            )),
        const SizedBox(height: 10),
        Text(
          running
              ? (f.isBreak ? 'Tanaffus' : 'Fokus davom etmoqda')
              : (f.stopwatchMode
                  ? 'Vaqt 0 dan sanaladi · ${kTreeNames[species].toLowerCase()} · ${isl.name} oroli'
                  : '${f.len} daqiqada ${kTreeNames[species].toLowerCase()} o’sadi · ${isl.name} oroli'),
          textAlign: TextAlign.center,
          style: TextStyle(color: t.mu, fontSize: 17),
        ),
        const SizedBox(height: 26),
        if (running)
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _ctl(_confirmStop, size: 72, child: _CtlGlyph(_Ctl.stop, color: t.mu, size: 22)),
            const SizedBox(width: 24),
            _ctl(f.togglePause,
                size: 96, filled: true, child: _CtlGlyph(f.paused ? _Ctl.play : _Ctl.pause, color: t.bg, size: 38)),
            const SizedBox(width: 24),
            if (f.isStopwatch)
              const SizedBox(width: 72)
            else
              _ctl(f.addFive,
                  size: 72,
                  child: Text('+5', style: TextStyle(color: t.mu, fontSize: 26, fontWeight: FontWeight.w700))),
          ])
        else
          FocusButton('▶ Vazifani boshlash',
              onTap: () => f.stopwatchMode ? f.startStopwatch(taskId: f.currentTask) : f.start(f.len, taskId: f.currentTask)),
      ],
    );
  }

  /// Seans ketayotganda to'liq ekranli taymer.
  Widget _runView(FocusStore f, String name, int species, int stage, int seconds) {
    final t = context.tokens;
    final isl = kFocusIslands[f.island];
    final total = (f.run?['tot'] as num?)?.toInt() ?? f.len * 60;
    final w = MediaQuery.sizeOf(context).width;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(children: [
          _ctl(f.back, size: 52, child: Icon(Icons.keyboard_arrow_down_rounded, color: t.tx, size: 28)),
          Expanded(
            child: Column(children: [
              Text(f.isBreak ? 'Tanaffus' : (f.isStopwatch ? 'Sekundomer' : 'Fokus'),
                  style: TextStyle(color: t.tx, fontSize: 20, fontWeight: FontWeight.w800)),
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.mu, fontSize: 13)),
            ]),
          ),
          const SizedBox(width: 52),
        ]),
      ),
      Expanded(
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: w,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TimerRing(
                  size: min(380.0, w * .92),
                  progress: f.progress,
                  child: IslandScene(island: isl, character: f.character, treeSpecies: species, treeStage: stage),
                ),
                const SizedBox(height: 20),
                Text(clock(seconds),
                    style: TextStyle(
                      color: t.tx,
                      fontSize: 72,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -3,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    )),
                const SizedBox(height: 8),
                Text(
                    f.isStopwatch
                        ? (f.elapsed >= kStopwatchFullMinutes * 60
                            ? 'Daraxt to’liq o’sdi'
                            : '$kStopwatchFullMinutes daqiqada to’liq o’sadi')
                        : '${mmss(total)} dan',
                    style: TextStyle(color: t.mu, fontSize: 20)),
              ]),
            ),
          ),
        ),
      ),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _ctl(_confirmStop, size: 72, child: _CtlGlyph(_Ctl.stop, color: t.mu, size: 22)),
        const SizedBox(width: 24),
        _ctl(f.togglePause,
            size: 96, filled: true, child: _CtlGlyph(f.paused ? _Ctl.play : _Ctl.pause, color: t.bg, size: 38)),
        const SizedBox(width: 24),
        if (f.isStopwatch)
          const SizedBox(width: 72)
        else
          _ctl(f.addFive,
              size: 72, child: Text('+5', style: TextStyle(color: t.mu, fontSize: 26, fontWeight: FontWeight.w700))),
      ]),
      SizedBox(height: 28 + MediaQuery.paddingOf(context).bottom),
    ]);
  }

  List<Widget> _lengthChips(FocusStore f, [VoidCallback? after]) => [
        for (final l in const [(25, 5), (50, 10)])
          FocusChip('${l.$1} · ${l.$2}', on: f.len == l.$1 && !f.custom && !f.stopwatchMode, onTap: () {
            f.setLength(l.$1, l.$2);
            after?.call();
          }),
        FocusChip('Maxsus${f.custom && !f.stopwatchMode ? ' · ${f.len}' : ''}', on: f.custom && !f.stopwatchMode, onTap: () async {
          after?.call();
          final v = await askText(context, 'Necha daqiqa? (5–180)', 'Saqlash', initial: '${f.len}', hint: 'Daqiqa', number: true);
          final m = int.tryParse(v ?? '');
          if (m != null && m >= 5 && m <= 180) f.setLength(m, max(5, (m / 5).round()), isCustom: true);
        }),
        FocusChip('Sekundomer', on: f.stopwatchMode, onTap: () {
          f.setStopwatchMode(true);
          after?.call();
        }),
      ];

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
        if (f.cancelPenaltyNow > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Reyting jarimasi: −${f.cancelPenaltyNow} ball',
              style: const TextStyle(color: Color(0xFFD9534F), fontWeight: FontWeight.w700),
            ),
          ),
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

/// Seans tugaganda oynani istalgan bo'limda ko'rsatadi.
class FocusEventHost extends ConsumerStatefulWidget {
  final Widget child;
  const FocusEventHost({super.key, required this.child});

  @override
  ConsumerState<FocusEventHost> createState() => _FocusEventHostState();
}

class _FocusEventHostState extends ConsumerState<FocusEventHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  void _check() {
    if (!mounted) return;
    final f = ref.read(focusProvider);
    final e = f.takeEvent();
    if (e == null) return;
    showFocusDialog<void>(context, (ctx) {
      final close = FocusButton('Yaxshi', onTap: () => Navigator.pop(ctx));
      final tree = f.lastTree;
      return Column(mainAxisSize: MainAxisSize.min, children: switch (e) {
        FocusEvent.done => [
            Image.asset(poseAsset(f.character, 7), width: 170),
            dialogTitle('Tabriklaymiz!'),
            Text('Vazifa bajarildi! ${kTreeNames[tree]}${tree == 0 ? '' : ' daraxti'} bog’ingizga qo’shildi'),
            FocusButton('☕ ${f.breakLen} daqiqa tanaffus', kind: BtnKind.outline, onTap: () {
              Navigator.pop(ctx);
              f.start(f.breakLen, brk: true);
            }),
            close,
          ],
        FocusEvent.breakDone => [
            Image.asset('assets/img/qalb-happy.png', width: 110),
            dialogTitle('Tanaffus tugadi'),
            const Text(UiStr.sYanaFokusgaTayyormisiz),
            close,
          ],
        FocusEvent.swDone => [
            Image.asset(poseAsset(f.character, 7), width: 170),
            dialogTitle('Tabriklaymiz!'),
            Text('Vazifa bajarildi! ${kTreeNames[tree]}${tree == 0 ? '' : ' daraxti'} '
                '${f.sessions.isEmpty ? 0 : (f.sessions.last['m'] as num?)?.toInt() ?? 0} daqiqa bilan bog’ingizga qo’shildi'),
            close,
          ],
        FocusEvent.swShort => [
            Image.asset(poseAsset(f.character, 3), width: 150),
            dialogTitle('Seans juda qisqa'),
            const Text(UiStr.s1DaqiqadanQisqaSeans),
            close,
          ],
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(focusProvider, (_, next) {
      if (next.event != null) WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    });
    return widget.child;
  }
}
