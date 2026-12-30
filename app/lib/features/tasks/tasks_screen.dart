import '../../core/widgets/tappable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/storage/unified_store.dart';
import '../focus/focus_data.dart';
import '../focus/focus_store.dart';
import '../home/home_screen.dart';
import '../timeline_editor/task_sheet.dart';
import '../../app/l10n/strings_ui.dart';

/// Vazifalar bo'limi — Timeline bilan BIR manba (`homeTimelineProvider`):
/// bu yerda qo'shilgan / bajarilgan / o'chirilgan vazifa Timeline, vidjet va
/// qulflash ekranida ham shunday bo'ladi (va aksincha).
class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  int _filterTab = 0; // 0: Bugun, 1: Keyingi, 2: Bajarilgan
  String _secFilter = 'all';

  String _todayHeader() {
    final now = DateTime.now();
    const days = ['Dushanba', 'Seshanba', 'Chorshanba', 'Payshanba', 'Juma', 'Shanba', 'Yakshanba'];
    const months = [
      'yanvar', 'fevral', 'mart', 'aprel', 'may', 'iyun',
      'iyul', 'avgust', 'sentabr', 'oktabr', 'noyabr', 'dekabr'
    ];
    return '${days[now.weekday - 1]}, ${now.day} ${months[now.month - 1]}';
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(_migrateOldTasks);
  }

  /// Avvalgi alohida ro'yxatdagi (data['tasks']) vazifalar bir marta Timeline'ga ko'chiriladi.
  Future<void> _migrateOldTasks() async {
    final prefs = ref.read(prefsStoreProvider);
    if (prefs.getString('tasks-to-tl') == '1') return;
    final store = ref.read(unifiedStoreProvider);
    await store.ensureLoaded();
    final n = ref.read(homeTimelineProvider.notifier);
    const secs = {-5: 'before_fajr', 0: 'fajr', 1: 'dhuhr', 2: 'asr', 3: 'maghrib', 4: 'isha', 5: 'after_isha'};
    for (final r in (store.getData('tasks') as List?) ?? const []) {
      if (r is! Map || '${r['t'] ?? ''}'.trim().isEmpty) continue;
      final g = r['g'] is List && (r['g'] as List).isNotEmpty ? ((r['g'] as List).first as num?)?.toInt() : null;
      final s = '${r['s'] ?? ''}';
      await n.add(
        section: secs[g] ?? 'before_fajr',
        title: '${r['t']}'.trim(),
        time: RegExp(r'^\d{1,2}:\d{2}$').hasMatch(s) ? s : '',
        date: '${r['d'] ?? ''}'.length == 10 ? '${r['d']}' : '',
        done: r['x'] == true,
      );
    }
    await prefs.setString('tasks-to-tl', '1');
  }

  void _openSheet({TimelineItem? edit}) => showTaskSheet(
        context,
        ref,
        edit: edit,
        section: _secFilter == 'all' ? null : _secFilter,
        defaultOnce: true,
      );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final now = DateTime.now();
    final all = ref.watch(homeTimelineProvider).where((e) => !e.isPrayer).toList();
    // Bugungi: bugun ishlaydiganlar + muddati o'tib bajarilmagan bir martaliklar.
    final tasks = all.where((e) => e.runsOn(now) || (e.isPastOnce(now) && !e.done)).toList();
    final upcoming = all.where((e) => !e.runsOn(now) && !e.isPastOnce(now)).toList();
    final doneCount = tasks.where((e) => e.done).length;

    final source = _filterTab == 1 ? upcoming : tasks;
    final filtered = source.where((task) {
      if (_filterTab == 2 && !task.done) return false;
      if (_filterTab == 0 && task.done) return false;
      if (_secFilter != 'all' && task.section != _secFilter) return false;
      return true;
    }).toList();
    final emptyTitle = switch (_filterTab) {
      1 => 'Keyingi vazifalar yo’q',
      2 => 'Hali bajarilgan vazifa yo’q',
      _ => tasks.isNotEmpty && tasks.every((e) => e.done) ? 'Barchasi bajarildi!' : 'Bugun vazifa yo’q',
    };

    return Stack(
      children: [
        CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
            Text(
              _todayHeader(),
              style: TextStyle(
                color: t.mu,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: t.card,
                borderRadius: BorderRadius.circular(22),
                boxShadow: t.cardShadow,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          StringsUz.today,
                          style: TextStyle(color: t.mu, fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        // Tor ekran va katta shriftda sig'ishi uchun kichrayadi.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '$doneCount',
                                style: TextStyle(
                                  color: t.ac,
                                  fontSize: 38,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '/ ${tasks.length} bajarildi',
                                style: TextStyle(
                                  color: t.tx,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: tasks.isEmpty ? 0 : doneCount / tasks.length,
                            minHeight: 7,
                            backgroundColor: t.bd,
                            valueColor: AlwaysStoppedAnimation(t.ac),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Icon(Icons.local_fire_department_rounded,
                                color: t.gold, size: 17),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                UiStr.sSeriyaniBoshlang,
                                style: TextStyle(
                                  color: t.tx,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Image.asset(
                    poseAsset(ref.watch(focusProvider.select((f) => f.character)), 4),
                    width: 88,
                    height: 88,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Icon(
                      Icons.fact_check_rounded,
                      color: t.ac,
                      size: 56,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterPill(
                    label: StringsUz.today,
                    selected: _filterTab == 0,
                    onTap: () => setState(() => _filterTab = 0),
                  ),
                  const SizedBox(width: 8),
                  _FilterPill(
                    label: 'Keyingi · ${upcoming.length}',
                    selected: _filterTab == 1,
                    onTap: () => setState(() => _filterTab = 1),
                  ),
                  const SizedBox(width: 8),
                  _FilterPill(
                    label: StringsUz.tasksDone,
                    selected: _filterTab == 2,
                    onTap: () => setState(() => _filterTab = 2),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _SectionChip(
                    label: StringsUz.tasksAll,
                    selected: _secFilter == 'all',
                    onTap: () => setState(() => _secFilter = 'all'),
                  ),
                  ...kPrayerSections.map(
                    (s) => Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: _SectionChip(
                        label: s.$2,
                        selected: _secFilter == s.$1,
                        onTap: () => setState(() => _secFilter = s.$1),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (filtered.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 36),
                child: Column(
                  children: [
                    Text(
                      emptyTitle,
                      style: TextStyle(color: t.tx, fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      UiStr.sYangiVazifaQoshishUchun,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: t.mu, fontSize: 13),
                    ),
                  ],
                ),
              )
                ]),
              ),
            ),
            // Vazifalar faqat ekranda ko'rinadiganlari quriladi (100+ vazifada tez).
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
              sliver: SliverList.builder(
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                final task = filtered[index];
                final meta = taskMeta(task);
                final overdue = task.isPastOnce(now) && !task.done;
                return RepaintBoundary(
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: t.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: t.bd),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.only(left: 6, right: 4),
                      onTap: () => _openSheet(edit: task),
                      leading: IconButton(
                        tooltip: task.done ? UiStr.a11yBekor : UiStr.a11yBajarildi,
                        icon: Icon(
                          task.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                          color: task.done ? t.ac : t.mu,
                          size: 26,
                        ),
                        // Keyingi kunlardagi vazifani bugun belgilab bo'lmaydi.
                        onPressed: _filterTab == 1
                            ? null
                            : () => ref.read(homeTimelineProvider.notifier).toggle(task.id),
                      ),
                      title: Text(
                        task.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: task.done ? t.mu : t.tx,
                          fontWeight: FontWeight.w700,
                          decoration: task.done ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      subtitle: meta.isEmpty && !overdue
                          ? null
                          : Text(
                              overdue ? 'Muddati o‘tgan · $meta' : meta,
                              style: TextStyle(
                                color: overdue ? const Color(0xFFD9534F) : t.mu,
                                fontSize: 12.5,
                              ),
                            ),
                      trailing: IconButton(tooltip: UiStr.sOchirish, 
                        icon: Icon(Icons.delete_outline_rounded, color: t.mu, size: 20),
                        onPressed: () => ref.read(homeTimelineProvider.notifier).remove(task.id),
                      ),
                    ),
                  ),
                );
                },
              ),
            ),
          ],
        ),
        Positioned(
          right: 16,
          bottom: 92,
          child: Tappable(
            onTap: () => _openSheet(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: t.ac,
                borderRadius: BorderRadius.circular(28),
                boxShadow: t.cardShadow,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_rounded, color: t.onAc, size: 22),
                  const SizedBox(width: 8),
                  Text(
                    StringsUz.tasksNew,
                    style: TextStyle(
                      color: t.onAc,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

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
