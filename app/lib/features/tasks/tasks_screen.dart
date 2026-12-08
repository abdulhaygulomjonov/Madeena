import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/storage/unified_store.dart';
import '../../core/widgets/modal_sheet.dart';
import '../home/home_screen.dart';

class TaskItem {
  final int id;
  final String title;
  final bool done;
  final String section;
  final String? startTime;
  final String? endTime;
  final String? repeat;
  final String? dueDate;

  const TaskItem({
    required this.id,
    required this.title,
    this.done = false,
    this.section = 'before_fajr',
    this.startTime,
    this.endTime,
    this.repeat,
    this.dueDate,
  });

  TaskItem copyWith({bool? done, String? title, String? section}) => TaskItem(
        id: id,
        title: title ?? this.title,
        done: done ?? this.done,
        section: section ?? this.section,
        startTime: startTime,
        endTime: endTime,
        repeat: repeat,
        dueDate: dueDate,
      );
}

class TasksNotifier extends StateNotifier<List<TaskItem>> {
  final UnifiedStore _store;
  StreamSubscription? _sub;

  TasksNotifier(this._store) : super([]) {
    _load();
    _sub = _store.changes.listen((_) => _load());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  static String _secFromG(dynamic g) {
    if (g is List && g.isNotEmpty) {
      final v = (g.first as num?)?.toInt() ?? -5;
      return switch (v) {
        -5 => 'before_fajr',
        0 => 'fajr',
        1 => 'dhuhr',
        2 => 'asr',
        3 => 'maghrib',
        4 => 'isha',
        5 => 'after_isha',
        _ => 'before_fajr',
      };
    }
    return 'before_fajr';
  }

  static int _gFromSec(String sec) => switch (sec) {
        'before_fajr' => -5,
        'fajr' => 0,
        'dhuhr' => 1,
        'asr' => 2,
        'maghrib' => 3,
        'isha' => 4,
        'after_isha' => 5,
        _ => -5,
      };

  Future<void> _load() async {
    await _store.ensureLoaded();
    final raw = (_store.getData('tasks') as List?) ?? const [];
    final list = <TaskItem>[];
    for (final r in raw) {
      if (r is! Map) continue;
      list.add(TaskItem(
        id: (r['id'] as num?)?.toInt() ?? 0,
        title: '${r['t'] ?? ''}',
        done: r['x'] == true,
        section: _secFromG(r['g']),
        startTime: (r['s']?.toString().isNotEmpty == true) ? '${r['s']}' : null,
        endTime: (r['e']?.toString().isNotEmpty == true) ? '${r['e']}' : null,
        dueDate: (r['d']?.toString().isNotEmpty == true) ? '${r['d']}' : null,
        repeat: r['rp'] is Map ? jsonEncode(r['rp']) : null,
      ));
    }
    state = list;
  }

  Future<void> add(String title, String section, {String? start, String? end, String? repeat}) async {
    final id = DateTime.now().millisecondsSinceEpoch;
    final now = DateTime.now();
    final d0 = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final item = TaskItem(
      id: id,
      title: title,
      section: section,
      startTime: start,
      endTime: end,
      repeat: repeat,
    );
    state = [item, ...state];
    await _store.mutateData((data) {
      final list = List<dynamic>.from((data['tasks'] as List?) ?? const []);
      list.insert(0, {
        'id': id,
        't': title,
        's': start ?? '',
        'e': end ?? '',
        'd': '',
        'x': false,
        'n': null,
        'g': [_gFromSec(section)],
        'd0': d0,
        'o': 0,
      });
      data['tasks'] = list;
    });
  }

  Future<void> toggle(int id) async {
    TaskItem? updated;
    state = [
      for (final t in state)
        if (t.id == id) (updated = t.copyWith(done: !t.done)) else t,
    ];
    if (updated != null) {
      await _store.mutateData((data) {
        final list = List<dynamic>.from((data['tasks'] as List?) ?? const []);
        for (final r in list) {
          if (r is Map && (r['id'] as num?)?.toInt() == id) {
            r['x'] = updated!.done;
            break;
          }
        }
        data['tasks'] = list;
      });
    }
  }

  Future<void> remove(int id) async {
    state = state.where((t) => t.id != id).toList();
    await _store.mutateData((data) {
      final list = List<dynamic>.from((data['tasks'] as List?) ?? const []);
      list.removeWhere((r) => r is Map && (r['id'] as num?)?.toInt() == id);
      data['tasks'] = list;
    });
  }
}

final tasksProvider = StateNotifierProvider<TasksNotifier, List<TaskItem>>((ref) {
  return TasksNotifier(ref.watch(unifiedStoreProvider));
});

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

  void _openNewTaskSheet() {
    final ctrl = TextEditingController();
    String selectedSec = 'before_fajr';
    showAppModal(
      context: context,
      title: StringsUz.tasksNew,
      child: StatefulBuilder(
        builder: (ctx, setS) {
          final t = context.tokens;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: ctrl,
                autofocus: true,
                style: TextStyle(color: t.tx),
                decoration: InputDecoration(
                  hintText: 'Vazifa nomi…',
                  hintStyle: TextStyle(color: t.mu),
                  filled: true,
                  fillColor: t.bg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: t.bd),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: kPrayerSections.map((s) {
                  final sel = selectedSec == s.$1;
                  return ChoiceChip(
                    label: Text(s.$2),
                    selected: sel,
                    selectedColor: t.ac,
                    labelStyle: TextStyle(
                      color: sel ? t.onAc : t.tx,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    onSelected: (_) => setS(() => selectedSec = s.$1),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: t.ac,
                  foregroundColor: t.onAc,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () {
                  final text = ctrl.text.trim();
                  if (text.isEmpty) return;
                  ref.read(tasksProvider.notifier).add(text, selectedSec);
                  Navigator.of(ctx).pop();
                },
                child: const Text(StringsUz.save, style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final tasks = ref.watch(tasksProvider);
    final doneCount = tasks.where((e) => e.done).length;
    final pendingCount = tasks.length - doneCount;

    final filtered = tasks.where((task) {
      if (_filterTab == 2 && !task.done) return false;
      if (_filterTab == 0 && task.done) return false;
      if (_secFilter != 'all' && task.section != _secFilter) return false;
      return true;
    }).toList();

    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
          children: [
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
                color: const Color(0xFF171412),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          StringsUz.today,
                          style: TextStyle(color: Color(0xFFB1977E), fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '$doneCount',
                              style: const TextStyle(
                                color: Color(0xFFF5A623),
                                fontSize: 38,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '/ ${tasks.length} bajarildi',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: tasks.isEmpty ? 0 : doneCount / tasks.length,
                            minHeight: 7,
                            backgroundColor: const Color(0xFF332D29),
                            valueColor: const AlwaysStoppedAnimation(Color(0xFFF5A623)),
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Row(
                          children: [
                            Icon(Icons.local_fire_department_rounded,
                                color: Color(0xFFE86A3B), size: 17),
                            SizedBox(width: 6),
                            Text(
                              'Seriyani boshlang',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Image.asset(
                    'assets/img/chars/qalb.webp',
                    width: 88,
                    height: 88,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.fact_check_rounded,
                      color: Color(0xFFF5A623),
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
                    label: 'Keyingi · $pendingCount',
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
                      'Bugun vazifa yo’q',
                      style: TextStyle(color: t.tx, fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Yangi vazifa qo’shish uchun pastdagi tugmani bosing',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: t.mu, fontSize: 13),
                    ),
                  ],
                ),
              )
            else
              ...filtered.map(
                (task) => RepaintBoundary(
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: t.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: t.bd),
                    ),
                    child: ListTile(
                      onTap: () => ref.read(tasksProvider.notifier).toggle(task.id),
                      leading: Icon(
                        task.done
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: task.done ? t.ac : t.mu,
                      ),
                      title: Text(
                        task.title,
                        style: TextStyle(
                          color: task.done ? t.mu : t.tx,
                          fontWeight: FontWeight.w700,
                          decoration: task.done ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      trailing: IconButton(
                        icon: Icon(Icons.delete_outline_rounded, color: t.mu, size: 20),
                        onPressed: () => ref.read(tasksProvider.notifier).remove(task.id),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        Positioned(
          right: 16,
          bottom: 92,
          child: GestureDetector(
            onTap: _openNewTaskSheet,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFF171412),
                borderRadius: BorderRadius.circular(28),
                boxShadow: t.cardShadow,
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_rounded, color: Colors.white, size: 22),
                  SizedBox(width: 8),
                  Text(
                    StringsUz.tasksNew,
                    style: TextStyle(
                      color: Colors.white,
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
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF171412) : t.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: selected ? Colors.transparent : t.bd),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : t.tx,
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
    return GestureDetector(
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
