part of 'tasks_screen.dart';

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPill({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Tappable(minTap: true, 
      selected: selected,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? t.ac : t.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: selected ? Colors.transparent : t.bd),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? t.onAc : t.tx,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _SectionChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SectionChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Tappable(minTap: true, 
      selected: selected,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? t.ac : t.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? Colors.transparent : t.bd),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? t.onAc : t.tx,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
