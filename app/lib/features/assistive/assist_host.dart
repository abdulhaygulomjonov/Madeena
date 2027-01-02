import '../../core/models/keys.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/router.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';
import 'assist_panel.dart';
import 'assist_store.dart';
import '../../app/l10n/strings_ui.dart';

const double _size = 54;
const double _margin = 6;

/// Barcha sahifalar ustida turadigan tugma. Accessibility xizmati yoqilgan
/// bo'lsa native tugma ishlaydi va bu yashiriladi (ikkita bo'lib qolmasin).
class AssistHost extends ConsumerStatefulWidget {
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;
  const AssistHost({super.key, required this.navigatorKey, required this.child});

  @override
  ConsumerState<AssistHost> createState() => _AssistHostState();
}

class _AssistHostState extends ConsumerState<AssistHost> with WidgetsBindingObserver {
  Timer? _poll;
  bool? _lastVis;
  Timer? _idleTimer;
  bool _idle = false;
  bool _panelOpen = false;
  Offset? _drag;
  String _theme = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _poll = Timer.periodic(const Duration(seconds: 10), (_) => _sync());
    Future.microtask(_sync);
    _wake();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _idleTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final native = ref.read(nativeChannelProvider);
    if (state == AppLifecycleState.resumed) {
      _sync();
    } else if (state == AppLifecycleState.paused) {
      _lastVis = null; // qaytganda holat qayta yuboriladi
      native.astVis(true); // boshqa ilovalar ustida native tugma ko'rinsin
    }
  }

  Future<void> _sync() async {
    if (!mounted) return;
    final life = WidgetsBinding.instance.lifecycleState;
    if (life != null && life != AppLifecycleState.resumed) return;
    // Qulf ekranida native tugma ham yashirinadi.
    final vis = ref.read(navProvider).unlocked;
    if (_lastVis != vis) {
      _lastVis = vis;
      await ref.read(nativeChannelProvider).astVis(vis);
    }
    if (!mounted) return;
    await ref.read(assistProvider.notifier).pull();
  }

  void _wake() {
    _idleTimer?.cancel();
    if (_idle) setState(() => _idle = false);
    _idleTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _idle = true);
    });
  }

  static String _hex(Color c) => '#${c.toARGB32().toRadixString(16).padLeft(8, '0')}';

  void _pushTheme(AppTokens t) {
    final json = jsonEncode({
      K.th: {
        K.ac: _hex(t.ac),
        K.card: _hex(t.card),
        K.bd: _hex(t.bd),
        K.tx: _hex(t.tx),
        K.bg: _hex(t.bg),
        K.mu: _hex(t.mu),
      },
    });
    if (json == _theme) return;
    _theme = json;
    ref.read(nativeChannelProvider).astSet(json);
  }

  Future<void> _open() async {
    final context = widget.navigatorKey.currentContext;
    if (context == null || _panelOpen) return;
    setState(() => _panelOpen = true);
    await showAssistPanel(context);
    if (mounted) setState(() => _panelOpen = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final s = ref.watch(assistProvider);
    final unlocked = ref.watch(navProvider.select((n) => n.unlocked));
    // Qulf holati o'zgarsa native tugma kutmasdan yangilanadi.
    ref.listen(navProvider.select((n) => n.unlocked), (_, __) => _sync());
    // Avval native holat o'qilsin, keyin yozilsin.
    if (s.loaded) _pushTheme(t);

    final screen = MediaQuery.sizeOf(context);
    final show = s.loaded && s.on && !s.native && unlocked && !_panelOpen;
    final maxTop = screen.height - _size - _margin - 70;
    final top = _drag?.dy ?? (s.y * screen.height).clamp(_margin + 40, maxTop < 46 ? 46.0 : maxTop);
    final left = _drag?.dx ?? (s.side == 0 ? _margin : screen.width - _size - _margin);

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (show)
          Positioned(
            left: left,
            top: top,
            child: Semantics(
              button: true,
              label: UiStr.sYordamchiTugma,
              child: Semantics(
                button: true,
                label: UiStr.sYordamchiTugma,
                onTap: _open,
                child: GestureDetector(
                onTapDown: (_) => _wake(),
                onTap: _open,
                onPanStart: (_) {
                  _wake();
                  setState(() => _drag = Offset(left, top));
                },
                onPanUpdate: (d) => setState(() {
                  final p = (_drag ?? Offset(left, top)) + d.delta;
                  _drag = Offset(
                    p.dx.clamp(0.0, screen.width - _size),
                    p.dy.clamp(0.0, screen.height - _size),
                  );
                }),
                onPanEnd: (_) {
                  final p = _drag;
                  if (p == null) return;
                  ref.read(assistProvider.notifier).setPosition(
                        p.dx + _size / 2 < screen.width / 2 ? 0 : 1,
                        p.dy / screen.height,
                      );
                  setState(() => _drag = null);
                  _wake();
                },
                onPanCancel: () => setState(() => _drag = null),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 250),
                  opacity: _idle && _drag == null ? 0.5 : 0.95,
                  child: Container(
                    width: _size,
                    height: _size,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: t.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: t.bd),
                      boxShadow: const [
                        BoxShadow(color: Color(0x380C121E), blurRadius: 14, offset: Offset(0, 4)),
                      ],
                    ),
                    child: Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: t.ac, shape: BoxShape.circle),
                      child: Container(
                        width: 21,
                        height: 21,
                        decoration: BoxDecoration(color: t.card, shape: BoxShape.circle),
                      ),
                    ),
                  ),
                ),
              ),
              ),
            ),
          ),
      ],
    );
  }
}
