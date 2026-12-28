// Fokus: orol tanlash oynasi.
part of 'focus_screen.dart';

class _IslandPicker extends ConsumerStatefulWidget {
  final int selected;
  const _IslandPicker({required this.selected});

  @override
  ConsumerState<_IslandPicker> createState() => _IslandPickerState();
}

class _IslandPickerState extends ConsumerState<_IslandPicker> {
  late final _scroll = ScrollController(initialScrollOffset: max(0.0, widget.selected * 84.0 - 84));

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final t = context.tokens;
    final f = ref.watch(focusProvider);
    return SizedBox(
      height: 112,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        controller: _scroll,
        itemCount: kFocusIslands.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final isl = kFocusIslands[i];
          final owned = f.owns('i:$i');
          return GestureDetector(
            onTap: () async {
              if (!owned) await showShopItem(context, shopIsland(i));
              f.setIsland(i);
            },
            child: Container(
              width: 76,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: t.bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: i == selected ? t.ac : t.bd, width: i == selected ? 2.5 : 1.5),
              ),
              child: Stack(fit: StackFit.expand, children: [
                Column(children: [
                  Opacity(opacity: owned ? 1 : .5, child: Image.asset(isl.thumb, width: 64, height: 64)),
                  Expanded(
                    child: Text(isl.name,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: t.tx, fontSize: 11, height: 1.15, fontWeight: FontWeight.w600)),
                  ),
                ]),
                if (!owned) Positioned(top: 0, right: 0, child: FocusIcon(FocusGlyph.lock, size: 13, color: t.tx)),
              ]),
            ),
          );
        },
      ),
    );
  }
}
