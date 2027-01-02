// Riverpod part-file scoping (#41): kept intentionally so part files share FocusStore protected members safely.
// Bir kutubxona ichidagi extension: protected a'zo chaqiruvi ataylab.
// ignore_for_file: invalid_use_of_protected_member
part of 'focus_screen.dart';

extension _FocusSections on _FocusScreenState {
  // ================= Daraxtlar / Orollar / Bog' =================
  Widget _sectionView(FocusStore f) {
    if (f.section == 's') return _SetupView(key: const ValueKey('focus-setup'), onTreeGrid: _treeGrid);
    final t = context.tokens;
    final title = const {K.t: 'Daraxtlar', K.i: 'Orollar', K.g: 'Bog’'}[f.section] ?? '';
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
      child: Tappable(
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
            Text(kTreeNames[i], textAlign: TextAlign.center, maxLines: 2, style: TextStyle(color: t.mu, fontSize: 12)),
          ]),
        ),
      ),
    );
  }

  List<int> _counts(FocusStore f, Iterable<FocusSession> list) {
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
    final list = f.sessions.where((s) => s.time >= from.millisecondsSinceEpoch).toList();
    final minutes = list.fold<int>(0, (a, s) => a + s.minutes);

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
          taskName: (s) => '${f.task(s.taskId)?.rawName ?? s.keptName ?? 'Vazifasiz'}',
          onEditNote: (s) async {
            final n = await askNote(context, 'Izoh', initial: s.note);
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
}
