part of 'zikr_screen.dart';

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  final IconData? icon;
  final VoidCallback? onTap;
  const _StatPill({required this.label, required this.value, this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: t.bd),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$label: $value', style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
          if (icon != null) ...[
            const SizedBox(width: 6),
            Icon(icon, size: 16, color: t.ac),
          ],
        ],
      ),
    );
    if (onTap == null) return pill;
    return Tappable(minTap: true, onTap: onTap, behavior: HitTestBehavior.opaque, child: pill);
  }
}

class _PromptDialog extends StatefulWidget {
  final String title;
  final String hint;
  final String initial;
  final bool number;
  const _PromptDialog({
    required this.title,
    required this.hint,
    required this.initial,
    required this.number,
  });

  @override
  State<_PromptDialog> createState() => _PromptDialogState();
}

class _PromptDialogState extends State<_PromptDialog> {
  late final TextEditingController _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _c,
        autofocus: true,
        keyboardType: widget.number ? TextInputType.number : TextInputType.text,
        inputFormatters: widget.number ? [FilteringTextInputFormatter.digitsOnly] : null,
        maxLength: widget.number ? 6 : 40,
        decoration: InputDecoration(hintText: widget.hint),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text(UiStr.sBekor)),
        FilledButton(onPressed: () => Navigator.of(context).pop(_c.text), child: const Text('Saqlash')),
      ],
    );
  }
}
