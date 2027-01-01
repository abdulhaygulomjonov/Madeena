part of 'focus_screen.dart';

extension _FocusTimerViews on _FocusScreenState {
  // ================= Taymer =================
  Widget _timerView(FocusStore f) {
    final t = context.tokens;
    final run = f.run;
    final running = run != null;
    final taskId = run?.taskId;
    final task = f.task(taskId);
    final name = '${task?.rawName ?? (running ? 'Fokus seansi' : 'Vazifa')}';
    final seconds = running ? f.shown : (f.stopwatchMode ? 0 : f.len * 60);
    final isl = kFocusIslands[f.island];
    final species = !running
        ? f.nextTree
        : (f.isBreak ? f.lastTree : run.tree ?? 0);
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
              final n = await askText(context, 'Vazifa nomi', 'Saqlash', initial: task.name);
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
            _ctl(_confirmStop, label: 'To’xtatish', size: 72, child: _CtlGlyph(_Ctl.stop, color: t.mu, size: 22)),
            const SizedBox(width: 24),
            _ctl(f.togglePause,
                label: f.paused ? 'Davom etish' : 'Pauza',
                size: 96, filled: true, child: _CtlGlyph(f.paused ? _Ctl.play : _Ctl.pause, color: t.bg, size: 38)),
            const SizedBox(width: 24),
            if (f.isStopwatch)
              const SizedBox(width: 72)
            else
              _ctl(f.addFive,
              label: '5 daqiqa qo’shish',
                  size: 72,
                  child: Text('+5', style: TextStyle(color: t.mu, fontSize: 26, fontWeight: FontWeight.w700))),
          ])
        else
          FocusButton('▶ Vazifani boshlash',
              onTap: () => f.stopwatchMode ? f.startStopwatch() : f.start(f.len)),
      ],
    );
  }

  /// Seans ketayotganda to'liq ekranli taymer.
  Widget _runView(FocusStore f, String name, int species, int stage, int seconds) {
    final t = context.tokens;
    final isl = kFocusIslands[f.island];
    final total = f.run?.totalSeconds ?? f.len * 60;
    final w = MediaQuery.sizeOf(context).width;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(children: [
          _ctl(f.back, label: 'Kichraytirish', size: 52, child: Icon(Icons.keyboard_arrow_down_rounded, color: t.tx, size: 28)),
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
        _ctl(_confirmStop, label: 'To’xtatish', size: 72, child: _CtlGlyph(_Ctl.stop, color: t.mu, size: 22)),
        const SizedBox(width: 24),
        _ctl(f.togglePause,
                label: f.paused ? 'Davom etish' : 'Pauza',
            size: 96, filled: true, child: _CtlGlyph(f.paused ? _Ctl.play : _Ctl.pause, color: t.bg, size: 38)),
        const SizedBox(width: 24),
        if (f.isStopwatch)
          const SizedBox(width: 72)
        else
          _ctl(f.addFive,
              label: '5 daqiqa qo’shish',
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
}
