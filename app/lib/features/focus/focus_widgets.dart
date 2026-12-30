// Orol sahnasi, daraxt, halqa, ikonkalar va oynalar.
import '../../core/widgets/tappable.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../app/theme/app_tokens.dart';
import 'focus_data.dart';
import '../../app/l10n/strings_ui.dart';

/// Orol va ko'lmakda turgan Qalb (nafas olish va suv halqalari animatsiyasi).
class IslandScene extends StatefulWidget {
  final Island island;
  final String character;
  final int? treeSpecies;
  final int treeStage;
  const IslandScene({super.key, required this.island, required this.character, this.treeSpecies, this.treeStage = 1});

  @override
  State<IslandScene> createState() => _IslandSceneState();
}

class _IslandSceneState extends State<IslandScene> with SingleTickerProviderStateMixin {
  // 15 s = nafas (5 s) va halqa (3 s) davrlarining umumiy karralisi.
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 15));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.island;
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(builder: (context, box) {
        final s = box.maxWidth;
        final w = s * i.w / 100;
        final h = w * 280 / 184;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Image.asset(i.image, gaplessPlayback: true, semanticLabel: i.name),
            ),
            if (widget.treeSpecies != null)
              Positioned(
                left: s * .10,
                width: s * .35,
                height: s * .35,
                top: s * .24 - s * .35,
                child: GrowingTree(species: widget.treeSpecies!, stage: widget.treeStage),
              ),
            Positioned(
              left: s * i.x / 100 - w / 2,
              top: s * i.y / 100 - h * .91,
              width: w,
              height: h,
              child: RepaintBoundary(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: -w * .10,
                      width: w * 1.2,
                      top: 0,
                      height: h * .94,
                      child: AnimatedBuilder(
                        animation: _c,
                        builder: (_, child) {
                          final k = (1 - cos(2 * pi * ((_c.value * 3) % 1))) / 2;
                          return Transform(
                            alignment: Alignment.bottomCenter,
                            transform: Matrix4.translationValues(0, -h * .94 * .012 * k, 0)
                              ..multiply(Matrix4.diagonal3Values(1, 1 + .012 * k, 1)),
                            child: child,
                          );
                        },
                        child: Image.asset(
                          poseAsset(widget.character, 2),
                          fit: BoxFit.contain,
                          alignment: Alignment.bottomCenter,
                          gaplessPlayback: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }
}

/// Bosqich o'zgarganda "pop" animatsiyasi bilan o'sadigan daraxt.
class GrowingTree extends StatelessWidget {
  final int species, stage;
  const GrowingTree({super.key, required this.species, required this.stage});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey('$species-$stage'),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.ease,
      builder: (_, v, child) {
        final scale = v < .6 ? .8 + (.27 * v / .6) : 1.07 - .07 * (v - .6) / .4;
        return Opacity(
          opacity: (.4 + v).clamp(0.0, 1.0),
          child: Transform.scale(scale: scale, alignment: Alignment.bottomCenter, child: child),
        );
      },
      child: Image.asset(treeAsset(species, stage), cacheWidth: 320, alignment: Alignment.bottomCenter, gaplessPlayback: true),
    );
  }
}

/// Soat belgili taymer halqasi.
class TimerRing extends StatelessWidget {
  final double progress, size;
  final Widget child;
  const TimerRing({super.key, required this.progress, required this.size, required this.child});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final inner = size * .84;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: CustomPaint(painter: _RingPainter(progress, t.bd, t.gold, t.trackerRing, t.trackerRing2))),
          Positioned(
            left: size * .08 + inner * .07,
            top: size * .08 + inner * .105,
            width: inner * .86,
            child: child,
          ),
          Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _DotPainter(progress, t.gold)))),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color track, gold, tick, major;
  _RingPainter(this.progress, this.track, this.gold, this.tick, this.major);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    for (var i = 0; i < 60; i++) {
      final big = i % 5 == 0;
      final dir = Offset(sin(i * pi / 30), -cos(i * pi / 30));
      canvas.drawLine(
        c + dir * r * (big ? .904 : .934),
        c + dir * r * .976,
        Paint()
          ..color = big ? major : tick
          ..strokeWidth = r * (big ? .022 : .013),
      );
    }
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = track;
    final rect = Rect.fromCircle(center: c, radius: size.width * .42 - 1.5);
    canvas.drawOval(rect, p);
    canvas.drawArc(rect, -pi / 2, 2 * pi * progress, false, p..color = gold);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.progress != progress || o.gold != gold || o.track != track;
}

class _DotPainter extends CustomPainter {
  final double progress;
  final Color gold;
  _DotPainter(this.progress, this.gold);

  @override
  void paint(Canvas canvas, Size size) {
    final a = 2 * pi * progress;
    final p = size.center(Offset.zero) + Offset(sin(a), -cos(a)) * (size.width * .42 - 1.5);
    canvas.drawCircle(p, 12, Paint()..color = gold.withValues(alpha: .3)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    canvas.drawCircle(p, 10, Paint()..color = gold.withValues(alpha: .25));
    canvas.drawCircle(p, 6, Paint()..color = gold);
  }

  @override
  bool shouldRepaint(_DotPainter o) => o.progress != progress || o.gold != gold;
}

// ---- veb ilovadagi SVG ikonkalar ----
enum FocusGlyph { cart, trophy, lock, pencil, trash }

class FocusIcon extends StatelessWidget {
  final FocusGlyph glyph;
  final double size;
  final Color color;
  const FocusIcon(this.glyph, {super.key, this.size = 24, required this.color});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _GlyphPainter(glyph, color));
}

class _GlyphPainter extends CustomPainter {
  final FocusGlyph g;
  final Color color;
  _GlyphPainter(this.g, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final fill = Paint()..color = color;
    switch (g) {
      case FocusGlyph.cart:
        canvas.drawPath(
          Path()
            ..moveTo(3, 4.5)
            ..lineTo(5.3, 4.5)
            ..lineTo(7, 13.7)
            ..quadraticBezierTo(7.3, 15, 8.6, 15)
            ..lineTo(16.8, 15)
            ..quadraticBezierTo(18.1, 15, 18.4, 13.8)
            ..lineTo(20, 8)
            ..lineTo(6.2, 8),
          line,
        );
        for (final x in [9.3, 16.7]) {
          canvas.drawCircle(Offset(x, 19), 1.3, fill);
          canvas.drawCircle(Offset(x, 19), 1.3, line);
        }
      case FocusGlyph.trophy:
        final cup = Path()
          ..moveTo(7.5, 3.5)
          ..lineTo(16.5, 3.5)
          ..lineTo(16.5, 9.7)
          ..arcToPoint(const Offset(7.5, 9.7), radius: const Radius.circular(4.5))
          ..close();
        final base = Path()
          ..addRect(const Rect.fromLTWH(9.3, 17.5, 5.4, 3))
          ..moveTo(8.3, 20.5)
          ..lineTo(15.7, 20.5);
        for (final p in [cup, base]) {
          canvas.drawPath(p, fill);
          canvas.drawPath(p, line);
        }
        canvas.drawPath(
          Path()
            ..moveTo(7.5, 5.5)
            ..lineTo(4.4, 5.5)
            ..quadraticBezierTo(4.2, 10, 8.1, 10.8)
            ..moveTo(16.5, 5.5)
            ..lineTo(19.6, 5.5)
            ..quadraticBezierTo(19.8, 10, 15.9, 10.8)
            ..moveTo(12, 14.2)
            ..lineTo(12, 17.5),
          line,
        );
      case FocusGlyph.pencil:
        canvas.drawPath(
          Path()
            ..moveTo(4, 20)
            ..lineTo(4.8, 15.8)
            ..lineTo(15.6, 5)
            ..quadraticBezierTo(16.6, 4, 17.6, 5)
            ..lineTo(19, 6.4)
            ..quadraticBezierTo(20, 7.4, 19, 8.4)
            ..lineTo(8.2, 19.2)
            ..close()
            ..moveTo(14, 6.8)
            ..lineTo(17.2, 10),
          line,
        );
      case FocusGlyph.trash:
        canvas.drawPath(
          Path()
            ..moveTo(4, 7)
            ..lineTo(20, 7)
            ..moveTo(9.5, 7)
            ..lineTo(9.5, 4.8)
            ..quadraticBezierTo(9.5, 4, 10.3, 4)
            ..lineTo(13.7, 4)
            ..quadraticBezierTo(14.5, 4, 14.5, 4.8)
            ..lineTo(14.5, 7)
            ..moveTo(6.2, 7)
            ..lineTo(7.1, 18.6)
            ..quadraticBezierTo(7.2, 20, 8.6, 20)
            ..lineTo(15.4, 20)
            ..quadraticBezierTo(16.8, 20, 16.9, 18.6)
            ..lineTo(17.8, 7)
            ..moveTo(10.2, 10.5)
            ..lineTo(10.2, 16.5)
            ..moveTo(13.8, 10.5)
            ..lineTo(13.8, 16.5),
          line,
        );
      case FocusGlyph.lock:
        canvas.drawRRect(RRect.fromLTRBR(5, 10, 19, 21, const Radius.circular(1.5)), fill);
        canvas.drawPath(
          Path()
            ..moveTo(8, 10)
            ..lineTo(8, 8)
            ..arcToPoint(const Offset(16, 8), radius: const Radius.circular(4))
            ..lineTo(16, 10),
          line..strokeWidth = 2,
        );
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter o) => o.color != color || o.g != g;
}

// ---- tugmalar va oynalar ----
enum BtnKind { primary, outline, ghost }

class FocusButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final BtnKind kind;
  final bool selected;
  const FocusButton(this.label, {super.key, required this.onTap, this.kind = BtnKind.primary, this.selected = false});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final primary = kind == BtnKind.primary;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Opacity(
        opacity: onTap == null ? .45 : 1,
        child: Material(
          color: primary ? t.ac : (kind == BtnKind.outline ? t.card : Colors.transparent),
          shape: StadiumBorder(
            side: kind == BtnKind.outline ? BorderSide(color: selected ? t.ac : t.bd, width: selected ? 2 : 1) : BorderSide.none,
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Container(
              height: primary ? 52 : 46,
              width: double.infinity,
              alignment: Alignment.center,
              child: Text(
                label,
                style: TextStyle(
                  color: primary ? t.onAc : (kind == BtnKind.ghost ? t.mu : t.tx),
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class FocusChip extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback? onTap;
  const FocusChip(this.label, {super.key, this.on = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Tappable(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? .5 : 1,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: on ? t.ac : t.card,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: on ? t.ac : t.bd),
          ),
          child: Text(label, style: TextStyle(color: on ? t.onAc : t.tx, fontSize: 15, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }
}

Future<T?> showFocusDialog<T>(BuildContext context, WidgetBuilder builder) {
  return showDialog<T>(
    context: context,
    barrierColor: const Color(0x7350301D),
    builder: (ctx) {
      final t = ctx.tokens;
      return Dialog(
        backgroundColor: t.card,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: DefaultTextStyle.merge(
              textAlign: TextAlign.center,
              style: TextStyle(color: t.tx),
              child: Builder(builder: builder),
            ),
          ),
        ),
      );
    },
  );
}

Widget dialogTitle(String s) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(s, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
    );

Future<String?> askText(BuildContext context, String title, String ok, {String initial = '', String hint = 'Vazifa nomi', bool number = false}) {
  var value = initial;
  return showFocusDialog<String>(context, (ctx) {
    void done() {
      if (value.trim().isNotEmpty) Navigator.pop(ctx, value.trim());
    }

    return Column(mainAxisSize: MainAxisSize.min, children: [
      dialogTitle(title),
      TextFormField(
        initialValue: initial,
        autofocus: true,
        maxLength: 60,
        textAlign: TextAlign.center,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(
          hintText: hint,
          counterText: '',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
        ),
        onChanged: (v) => value = v,
        onFieldSubmitted: (_) => done(),
      ),
      FocusButton(ok, onTap: done),
      FocusButton('Bekor qilish', kind: BtnKind.outline, onTap: () => Navigator.pop(ctx)),
    ]);
  });
}


/// Izoh kiritish oynasi (ko'p qatorli). Bo'sh saqlansa izoh o'chadi. Bekor qilinsa null.
Future<String?> askNote(BuildContext context, String title, {String initial = ''}) {
  var value = initial;
  return showFocusDialog<String>(context, (ctx) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      dialogTitle(title),
      TextFormField(
        initialValue: initial,
        autofocus: true,
        maxLength: 300,
        minLines: 3,
        maxLines: 6,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          hintText: UiStr.sIzohIxtiyoriy,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
        ),
        onChanged: (v) => value = v,
      ),
      FocusButton('Saqlash', onTap: () => Navigator.pop(ctx, value.trim())),
      FocusButton('Bekor qilish', kind: BtnKind.outline, onTap: () => Navigator.pop(ctx)),
    ]);
  });
}
