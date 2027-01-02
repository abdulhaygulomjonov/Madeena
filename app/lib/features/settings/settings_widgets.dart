part of 'settings_screen.dart';

class _PrefRow extends StatelessWidget {
  final MadeenaGlyph glyph;
  final String title;
  final String value;
  final VoidCallback onTap;

  const _PrefRow({
    required this.glyph,
    required this.title,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: t.wsel,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: MadeenaIcon(glyph, size: 20),
      ),
      title: Text(title, style: TextStyle(color: t.tx, fontSize: 15.5, fontWeight: FontWeight.w700)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Katta shriftda qiymat qatorni to'ldirib yubormasin.
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.28),
            child: Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: t.mu, fontSize: 13.5)),
          ),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right_rounded, color: t.mu, size: 20),
        ],
      ),
    );
  }
}
