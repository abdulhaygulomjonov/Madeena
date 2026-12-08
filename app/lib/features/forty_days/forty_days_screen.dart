import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';

class FortyDaysScreen extends ConsumerStatefulWidget {
  const FortyDaysScreen({super.key});

  @override
  ConsumerState<FortyDaysScreen> createState() => _FortyDaysScreenState();
}

class _FortyDaysScreenState extends ConsumerState<FortyDaysScreen> {
  bool _muslima = false;
  int _pillar = 0; // 0: Tana, 1: Ruh, 2: Din
  bool _overall = false; // false: Bugun, true: Umumiy
  double _rotY = 0.0;
  double _fontSize = 14.0;

  static const _pillars = ['Tana', 'Ruh', 'Din'];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 108),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: t.card,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: t.bd),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SegBtn(
                    label: 'Muslim',
                    selected: !_muslima,
                    onTap: () => setState(() => _muslima = false),
                  ),
                  _SegBtn(
                    label: 'Muslima',
                    selected: _muslima,
                    onTap: () => setState(() => _muslima = true),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: () => setState(() => _fontSize = (_fontSize - 1).clamp(10, 22)),
              icon: Text('A−', style: TextStyle(color: t.tx, fontWeight: FontWeight.w800)),
            ),
            Text('${_fontSize.toInt()}', style: TextStyle(color: t.mu, fontSize: 12)),
            IconButton(
              onPressed: () => setState(() => _fontSize = (_fontSize + 1).clamp(10, 22)),
              icon: Text('A+', style: TextStyle(color: t.tx, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Center(
          child: Text(
            'SALOMATLIK',
            style: TextStyle(
              color: t.mu,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.0,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: List.generate(_pillars.length, (i) {
            final sel = _pillar == i;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(left: i == 0 ? 0 : 8),
                child: GestureDetector(
                  onTap: () => setState(() => _pillar = i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: sel ? const Color(0xFF1BB36B) : t.card,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: sel ? Colors.transparent : t.bd),
                    ),
                    child: Text(
                      _pillars[i],
                      style: TextStyle(
                        color: sel ? Colors.white : t.tx,
                        fontSize: _fontSize,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 14),
        GestureDetector(
          onHorizontalDragUpdate: (d) {
            setState(() => _rotY += d.delta.dx * 0.015);
          },
          child: Container(
            height: 360,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: t.bd),
            ),
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.001)
                ..rotateY(_rotY),
              child: Icon(
                _muslima ? Icons.accessibility_new_rounded : Icons.accessibility_rounded,
                size: 240,
                color: const Color(0xFF1BB36B).withValues(alpha: 0.25),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: t.bd),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _SegBtn(
                  label: StringsUz.today,
                  selected: !_overall,
                  onTap: () => setState(() => _overall = false),
                ),
                _SegBtn(
                  label: 'Umumiy',
                  selected: _overall,
                  onTap: () => setState(() => _overall = true),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SegBtn extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegBtn({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? t.ac : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? t.onAc : t.mu,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
