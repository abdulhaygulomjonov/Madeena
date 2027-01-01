import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../home/home_screen.dart';
import 'task_sheet.dart';
import '../../app/l10n/strings_ui.dart';

/// Kun jadvali tahrirlash ekrani.
/// Bu yerda qo'shilgan vazifalar bosh sahifadagi timeline, vidjet va
/// qulflash ekraniga avtomatik ketadi (homeTimelineProvider orqali).
class TimelineEditorScreen extends ConsumerStatefulWidget {
  const TimelineEditorScreen({super.key});

  @override
  ConsumerState<TimelineEditorScreen> createState() => _TimelineEditorScreenState();
}

class _TimelineEditorScreenState extends ConsumerState<TimelineEditorScreen> {
  /// Vazifa qo'shish / tahrirlash — Vazifalar bo'limi bilan bir xil oyna.
  void _itemSheet({TimelineItem? edit, String? section, String? title}) =>
      showTaskSheet(context, ref, edit: edit, section: section, title: title);

  Widget _card(AppTokens t, {required Widget child}) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: t.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: t.bd),
        ),
        child: child,
      );

  String _subtitleOf(TimelineItem it) => it.isPrayer ? it.subtitle : taskMeta(it);

  /// O'zingiz qo'shgan vazifa: yuqoriga / pastga siljitish tugmalari + o'chirish.
  Widget _userTrailing(AppTokens t, TimelineItem it) {
    final n = ref.read(homeTimelineProvider.notifier);
    final up = n.canMove(it.id, -1);
    final dn = n.canMove(it.id, 1);
    Widget arrow(IconData icon, bool on, int dir) => IconButton(
          tooltip: dir < 0 ? UiStr.a11yYuqoriga : UiStr.a11yPastga,
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 34, minHeight: 40),
          icon: Icon(icon, color: on ? t.ac : t.mu.withValues(alpha: 0.35), size: 24),
          onPressed: on ? () => n.move(it.id, dir) : null,
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (up || dn) ...[
          arrow(Icons.keyboard_arrow_up_rounded, up, -1),
          arrow(Icons.keyboard_arrow_down_rounded, dn, 1),
        ],
        IconButton(tooltip: UiStr.sOchirish, 
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          icon: Icon(Icons.delete_outline, color: t.mu),
          onPressed: () => n.remove(it.id),
        ),
      ],
    );
  }

  List<Widget> _timelineTab(AppTokens t, List<TimelineItem> items) {
    final out = <Widget>[];
    for (final sec in kPrayerSections) {
      final secItems = items.where((i) => i.section == sec.$1).toList();
      out.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 0, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  sec.$2,
                  style: TextStyle(color: t.mu, fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(tooltip: UiStr.sQoshish, 
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.add_circle_outline_rounded, color: t.ac),
                onPressed: () => _itemSheet(section: sec.$1),
              ),
            ],
          ),
        ),
      );
      for (final it in secItems) {
        out.add(
          _card(
            t,
            child: ListTile(
              onTap: it.isPrayer ? null : () => _itemSheet(edit: it),
              title: Text(it.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.tx, fontSize: 15, height: 1.3, fontWeight: FontWeight.w700)),
              subtitle: _subtitleOf(it).isEmpty
                  ? null
                  : Text(_subtitleOf(it), style: TextStyle(color: t.mu, fontSize: 12.5)),
              trailing: it.isPrayer
                  ? Icon(Icons.lock_outline_rounded, color: t.mu, size: 18)
                  : _userTrailing(t, it),
            ),
          ),
        );
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final items = ref.watch(homeTimelineProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          // Katta shriftda tugma pastga tushadi, ekrandan toshmaydi.
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  label: const Text(UiStr.sKunJadvali),
                  selected: true,
                  showCheckmark: false,
                  selectedColor: t.ac,
                  labelStyle: TextStyle(color: t.onAc, fontWeight: FontWeight.w700),
                  onSelected: (_) {},
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: t.ac, foregroundColor: t.onAc),
                  onPressed: () => _itemSheet(),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text(UiStr.sVazifa),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: _timelineTab(t, items),
          ),
        ),
      ],
    );
  }
}
