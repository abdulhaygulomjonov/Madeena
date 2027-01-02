import 'package:flutter/material.dart';

/// Ilova ochilganda qisqa vaqt ko'rinadigan splash (ochiq / tungi rejim rasmlari).
/// Asosiy ekran pastda yuklanib turadi, splash esa ustidan asta yo'qoladi.
class SplashGate extends StatefulWidget {
  final Widget child;
  const SplashGate({super.key, required this.child});

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate>
    with SingleTickerProviderStateMixin {
  static const _lightAsset = 'assets/img/splash_light.webp';
  static const _darkAsset = 'assets/img/splash_dark.webp';
  static const _lightBg = Color(0xFFFBF9F4);
  static const _darkBg = Color(0xFF0C1613);

  late final AnimationController _c;
  late final Animation<double> _opacity;
  bool _done = false;
  bool _cached = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _opacity = Tween<double>(begin: 1, end: 0).animate(CurvedAnimation(
      parent: _c,
      curve: const Interval(0.65, 1.0, curve: Curves.easeInOut),
    ));
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        setState(() => _done = true);
      }
    });
    _c.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_cached) {
      _cached = true;
      precacheImage(const AssetImage(_lightAsset), context);
      precacheImage(const AssetImage(_darkAsset), context);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return widget.child;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _opacity,
            builder: (context, _) {
              final o = _opacity.value;
              return IgnorePointer(
                ignoring: o < 0.5,
                child: Opacity(
                  opacity: o,
                  child: ColoredBox(
                    color: dark ? _darkBg : _lightBg,
                    child: Image.asset(
                      dark ? _darkAsset : _lightAsset,
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                      gaplessPlayback: true,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
