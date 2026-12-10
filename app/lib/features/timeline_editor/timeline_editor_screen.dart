import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/storage/unified_store.dart';
import '../../core/widgets/modal_sheet.dart';
import '../home/home_screen.dart';

/// Kun jadvali tahrirlash ekrani.
/// Bu yerda qo'shilgan vazifalar bosh sahifadagi timeline, vidjet va
/// qulflash ekraniga avtomatik ketadi (homeTimelineProvider orqali).
class TimelineEditorScreen extends ConsumerStatefulWidget {
  const TimelineEditorScreen({super.key});

  @override
  ConsumerState<TimelineEditorScreen> createState() => _TimelineEditorScreenState();
}

class _TimelineEditorScreenState extends ConsumerState<TimelineEditorScreen> {
  static const String _actKey = 'tl_activities';
  int _tab = 0; // 0: Kun jadvali, 1: Faoliyatlar
  List<String> _acts = [];

  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _loadActs();
    _sub = ref.read(unifiedStoreProvider).changes.listen((_) => _loadActs());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _loadActs() async {
    final store = ref.read(unifiedStoreProvider);
    await store.ensureLoaded();
    final raw = (store.getData('acts') as List?) ?? const [];
    final list = <String>[];
    for (final a in raw) {
      if (a is Map && a['n'] != null) {
        list.add('${a['n']}');
      } else if (a is String) {
        list.add(a);
      }
    }
    if (mounted) setState(() => _acts = list);
  }

  Future<void> _saveActs() async {
    await ref.read(unifiedStoreProvider).mutateData((data) {
      final existing = List<dynamic>.from((data['acts'] as List?) ?? const []);
      final byName = <String, Map>{};
      for (final a in existing) {
        if (a is Map && a['n'] != null) byName['${a['n']}'] = a;
      }
      data['acts'] = [
        for (final name in _acts)
          byName[name] ??
              {
                'id': DateTime.now().millisecondsSinceEpoch + name.hashCode.abs() % 1000,
                'n': name,
                'i': 'dot',
                'c': '#1e88e5',
              },
      ];
    });
  }

  String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  /// Vazifa qo'shish / tahrirlash oynasi.
  void _itemSheet({TimelineItem? edit, String? section, String? title}) {
    final ctrl = TextEditingController(text: edit?.title ?? title ?? '');
    var sec = edit?.section ?? section ?? 'before_fajr';
    var time = edit?.subtitle ?? '';
    var days = <int>[...(edit?.days ?? const <int>[])];
    var mdays = <int>[...(edit?.mdays ?? const <int>[])];
    final t = context.tokens;
    // Joriy oyda necha kun bor (28/29/30/31): telefon taqvimidan, internetsiz.
    final now = DateTime.now();
    final monthDays = DateTime(now.year, now.month + 1, 0).day;
    const months = [
      'Yanvar', 'Fevral', 'Mart', 'Aprel', 'May', 'Iyun',
      'Iyul', 'Avgust', 'Sentabr', 'Oktabr', 'Noyabr', 'Dekabr',
    ];
    showAppModal(
      context: context,
      title: edit == null ? '+ Vazifa' : 'Tahrirlash',
      flexChild: true,
      child: StatefulBuilder(
        builder: (ctx, setS) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
            const SizedBox(height: 4),
            TextField(
              controller: ctrl,
              autofocus: edit == null,
              decoration: const InputDecoration(hintText: 'Vazifa nomi…'),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final s in kPrayerSections)
                  ChoiceChip(
                    label: Text(s.$2),
                    selected: sec == s.$1,
                    selectedColor: t.ac,
                    labelStyle: TextStyle(
                      color: sec == s.$1 ? t.onAc : t.tx,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) => setS(() => sec = s.$1),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.schedule_rounded, size: 18),
                    label: Text(time.isEmpty ? 'Vaqt (ixtiyoriy)' : time),
                    onPressed: () async {
                      final init = TimeOfDay.now();
                      final picked = await showTimePicker(context: ctx, initialTime: init);
                      if (picked != null) setS(() => time = _fmt(picked));
                    },
                  ),
                ),
                if (time.isNotEmpty)
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: t.mu),
                    onPressed: () => setS(() => time = ''),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Takrorlanishi', style: TextStyle(color: t.mu, fontSize: 12.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  label: const Text('Har kuni'),
                  selected: days.isEmpty && mdays.isEmpty,
                  selectedColor: t.ac,
                  labelStyle: TextStyle(
                    color: days.isEmpty && mdays.isEmpty ? t.onAc : t.tx,
                    fontWeight: FontWeight.w700,
                  ),
                  onSelected: (_) => setS(() {
                    days = [];
                    mdays = [];
                  }),
                ),
                for (var d = 1; d <= 7; d++)
                  ChoiceChip(
                    label: Text(_dayNames[d - 1]),
                    selected: days.contains(d),
                    selectedColor: t.ac,
                    labelStyle: TextStyle(color: days.contains(d) ? t.onAc : t.tx, fontWeight: FontWeight.w700),
                    onSelected: (_) => setS(() {
                      mdays = [];
                      if (days.contains(d)) {
                        days = [...days]..remove(d);
                      } else {
                        days = [...days, d]..sort();
                      }
                      if (days.length == 7) days = [];
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text('Oyning kunlari · ${months[now.month - 1]} ($monthDays kun)', style: TextStyle(color: t.mu, fontSize: 12.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 2,
              children: [
                // Boshqa oyda tanlangan kun (masalan 31) tahrirlashda yo'qolib qolmasin.
                for (var d = 1; d <= 31; d++)
                  if (d <= monthDays || mdays.contains(d))
                  ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    label: SizedBox(width: 22, child: Center(child: Text('$d'))),
                    showCheckmark: false,
                    selected: mdays.contains(d),
                    selectedColor: t.ac,
                    labelStyle: TextStyle(
                      color: mdays.contains(d) ? t.onAc : t.tx,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                    onSelected: (_) => setS(() {
                      days = [];
                      if (mdays.contains(d)) {
                        mdays = [...mdays]..remove(d);
                      } else {
                        mdays = [...mdays, d]..sort();
                      }
                    }),
                  ),
              ],
            ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () async {
                final text = ctrl.text.trim();
                if (text.isEmpty) return;
                final n = ref.read(homeTimelineProvider.notifier);
                if (edit == null) {
                  await n.add(section: sec, title: text, time: time, days: days, mdays: mdays);
                } else {
                  await n.edit(edit.id, section: sec, title: text, time: time, days: days, mdays: mdays);
                }
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Saqlash'),
            ),
          ],
        ),
      ),
    );
  }

  void _actSheet() {
    final ctrl = TextEditingController();
    showAppModal(
      context: context,
      title: '+ Faoliyat',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 4),
          TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Faoliyat nomi…'),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              final text = ctrl.text.trim();
              if (text.isEmpty) return;
              setState(() => _acts = [..._acts, text]);
              await _saveActs();
              if (mounted) Navigator.of(context).pop();
            },
            child: const Text('Saqlash'),
          ),
        ],
      ),
    );
  }

  Widget _card(AppTokens t, {required Widget child}) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: t.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: t.bd),
        ),
        child: child,
      );

  static const List<String> _dayNames = ['Du', 'Se', 'Ch', 'Pa', 'Ju', 'Sh', 'Ya'];

  String _subtitleOf(TimelineItem it) {
    final parts = <String>[
      if (it.subtitle.isNotEmpty) it.subtitle,
      if (!it.isPrayer && it.days.isNotEmpty) [for (final d in it.days) _dayNames[d - 1]].join(' '),
      if (!it.isPrayer && it.mdays.isNotEmpty) 'Sana: ${it.mdays.join(', ')}',
    ];
    return parts.join(' · ');
  }

  /// O'zingiz qo'shgan vazifa: yuqoriga / pastga siljitish tugmalari + o'chirish.
  Widget _userTrailing(AppTokens t, TimelineItem it) {
    final n = ref.read(homeTimelineProvider.notifier);
    final up = n.canMove(it.id, -1);
    final dn = n.canMove(it.id, 1);
    Widget arrow(IconData icon, bool on, int dir) => IconButton(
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
        IconButton(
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
              IconButton(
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

  List<Widget> _activitiesTab(AppTokens t) {
    if (_acts.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: 48),
          child: Center(
            child: Text(
              'Faoliyatlar — tez qo’shish uchun shablonlar.\n“+ Faoliyat” bilan yarating.',
              textAlign: TextAlign.center,
              style: TextStyle(color: t.mu),
            ),
          ),
        ),
      ];
    }
    return [
      for (var i = 0; i < _acts.length; i++)
        _card(
          t,
          child: ListTile(
            title: Text(_acts[i],
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: t.tx, fontSize: 15, height: 1.3, fontWeight: FontWeight.w700)),
            subtitle: Text('Jadvalga qo’shish uchun +', style: TextStyle(color: t.mu, fontSize: 12.5)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(Icons.add_circle_outline_rounded, color: t.ac),
                  onPressed: () => _itemSheet(title: _acts[i]),
                ),
                IconButton(
                  icon: Icon(Icons.delete_outline, color: t.mu),
                  onPressed: () async {
                    setState(() => _acts = [
                          for (var j = 0; j < _acts.length; j++)
                            if (j != i) _acts[j],
                        ]);
                    await _saveActs();
                  },
                ),
              ],
            ),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final items = ref.watch(homeTimelineProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('Kun jadvali'),
                selected: _tab == 0,
                selectedColor: t.ac,
                labelStyle: TextStyle(color: _tab == 0 ? t.onAc : t.tx, fontWeight: FontWeight.w700),
                onSelected: (_) => setState(() => _tab = 0),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Faoliyatlar'),
                selected: _tab == 1,
                selectedColor: t.ac,
                labelStyle: TextStyle(color: _tab == 1 ? t.onAc : t.tx, fontWeight: FontWeight.w700),
                onSelected: (_) => setState(() => _tab = 1),
              ),
              const Spacer(),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: t.ac, foregroundColor: t.onAc),
                onPressed: _tab == 0 ? () => _itemSheet() : _actSheet,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(_tab == 0 ? 'Vazifa' : 'Faoliyat'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: _tab == 0 ? _timelineTab(t, items) : _activitiesTab(t),
          ),
        ),
      ],
    );
  }
}
