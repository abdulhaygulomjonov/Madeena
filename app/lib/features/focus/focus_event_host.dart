part of 'focus_screen.dart';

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
