import 'package:flutter/material.dart';

/// Maxsus ko'rinishli tugmalar uchun `GestureDetector` o'rniga:
/// bosilganda xiralashadi va ekran o'quvchiga tugma ekanini bildiradi.
class Tappable extends StatefulWidget {
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final HitTestBehavior? behavior;
  final bool? selected;
  final String? label;
  /// true: ko'rinishi o'zgarmasdan bosish maydoni kamida 48x48 bo'ladi.
  final bool minTap;
  final Widget child;

  const Tappable({
    this.minTap = false,
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.behavior,
    this.selected,
    this.label,
  });

  @override
  State<Tappable> createState() => _TappableState();
}

class _TappableState extends State<Tappable> {
  bool _down = false;

  void _press(bool v) {
    if (mounted && _down != v) setState(() => _down = v);
  }

  /// Ota o'lchamni qat'iy belgilagan bo'lsa bola o'z kengligida qoladi,
  /// aks holda ko'rinishi o'zgarmay, atrofida bosiladigan bo'sh joy qo'shiladi.
  Widget _minArea(Widget child) => LayoutBuilder(
        builder: (context, c) => ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: c.hasTightWidth || c.hasTightHeight
              ? child
              : Center(widthFactor: 1, heightFactor: 1, child: child),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final tap = widget.onTap;
    return Semantics(
      container: true,
      button: tap != null,
      selected: widget.selected,
      label: widget.label,
      child: GestureDetector(
        behavior: widget.minTap ? HitTestBehavior.opaque : widget.behavior ?? HitTestBehavior.opaque,
        onTap: tap,
        onLongPress: widget.onLongPress,
        onTapDown: tap == null ? null : (_) => _press(true),
        onTapUp: tap == null ? null : (_) => _press(false),
        onTapCancel: tap == null ? null : () => _press(false),
        child: AnimatedOpacity(
          opacity: _down ? 0.6 : 1,
          duration: const Duration(milliseconds: 80),
          child: widget.minTap ? _minArea(widget.child) : widget.child,
        ),
      ),
    );
  }
}
