// Profil bo'limi: daraja, ball, seriya, grafik, reyting (do'stlar/umumiy), rekordlar, yutuqlar.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/widgets/modal_sheet.dart';
import '../focus/focus_data.dart';
import '../focus/focus_store.dart';
import '../settings/profile_screen.dart';
import 'achievements_section.dart';
import 'leaderboard_section.dart';
import 'profile_state.dart';
import 'profile_widgets.dart';
import 'xp_engine.dart';

class ProfileTab extends ConsumerStatefulWidget {
  const ProfileTab({super.key});

  @override
  ConsumerState<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends ConsumerState<ProfileTab> {
  XpPeriod _period = XpPeriod.week;
  bool _global = false;
  bool _rulesOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load({bool interactive = false}) async {
    if (!mounted) return;
    final c = ref.read(leaderboardProvider.notifier);
    if (!ref.read(leaderboardProvider).joined) return;
    if (_global) {
      await c.loadTop(_period, interactive: interactive);
    } else {
      await c.loadFriends(interactive: interactive);
    }
  }

  static const _weekNames = ['Du', 'Se', 'Ch', 'Pa', 'Ju', 'Sh', 'Ya'];

  List<String> _labels(XpSummary s) {
    switch (_period) {
      case XpPeriod.today:
        return [for (var h = 0; h < 24; h++) (h % 6 == 0) ? '$h' : ''];
      case XpPeriod.week:
        return _weekNames;
      case XpPeriod.month:
        final n = s.monthXpDays.length;
        return [for (var d = 1; d <= n; d++) (d == 1 || d % 5 == 0) ? '$d' : ''];
    }
  }

  int _highlight(XpSummary s) => switch (_period) {
        XpPeriod.today => s.now.hour,
        XpPeriod.week => s.now.weekday - 1,
        XpPeriod.month => s.now.day - 1,
      };

  String _periodTitle() => switch (_period) {
        XpPeriod.today => 'Bugungi ball',
        XpPeriod.week => 'Shu haftadagi ball',
        XpPeriod.month => 'Shu oydagi ball',
      };

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final s = ref.watch(xpSummaryProvider);
    final friends = ref.watch(leaderboardProvider.select((l) => l.friends.length));

    return RefreshIndicator(
      onRefresh: () => _load(interactive: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 108),
        children: [
          _header(context, t, s),
          const SizedBox(height: 12),
          _quickStats(context, t, s),
          const SectionTitle('Ball va reyting'),
          SegmentedTabs(
            labels: const ['Bugun', 'Hafta', 'Oy'],
            index: _period.index,
            onChanged: (i) {
              setState(() => _period = XpPeriod.values[i]);
              if (_global) _load();
            },
          ),
          const SizedBox(height: 12),
          _chartCard(t, s),
          const SizedBox(height: 12),
          LeaderboardSection(
            summary: s,
            period: _period,
            global: _global,
            onScopeChanged: (g) {
              setState(() => _global = g);
              _load();
            },
            onReload: ({bool interactive = false}) => _load(interactive: interactive),
          ),
          const SectionTitle('Rekordlar'),
          _records(t, s),
          const SectionTitle('Yutuqlar'),
          AchievementsSection(summary: s, friends: friends),
          const SectionTitle('Ball qanday hisoblanadi?'),
          _rules(t, s),
          _leaveButton(context, t),
        ],
      ),
    );
  }

  // ---- sarlavha: avatar, ism, daraja ----
  Widget _header(BuildContext context, AppTokens t, XpSummary s) {
    final p = ref.watch(profileProvider);
    final lvl = s.level;
    final color = Color(lvl.color);
    final toNext = xpToNextLevel(s.totalXp);
    final nextName = s.levelIndex < kXpLevels.length - 1 ? kXpLevels[s.levelIndex + 1].name : '';
    final name = p.fullName.isEmpty ? 'Foydalanuvchi' : p.fullName;
    final hasAvatar = p.avatarPath.isNotEmpty && File(p.avatarPath).existsSync();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: profileCardDeco(t, border: color.withValues(alpha: 0.5)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 68,
            height: 68,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: color, width: 3)),
            child: ClipOval(
              child: hasAvatar
                  ? Image.file(File(p.avatarPath), fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _initial(name, color))
                  : _initial(name, color),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.tx, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(20)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.workspace_premium_rounded, size: 16, color: color),
                  const SizedBox(width: 5),
                  Text(lvl.name, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 13)),
                ]),
              ),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${s.totalXp}', style: TextStyle(color: t.tx, fontSize: 26, fontWeight: FontWeight.w800, height: 1)),
            Text('ball', style: TextStyle(color: t.mu, fontSize: 12.5, fontWeight: FontWeight.w600)),
          ]),
        ]),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: s.levelProgress,
            minHeight: 9,
            backgroundColor: t.bd,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          toNext == null ? 'Eng yuqori daraja — Ustoz!' : '$nextName darajasigacha yana $toNext ball',
          style: TextStyle(color: t.mu, fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
      ]),
    );
  }

  Widget _initial(String name, Color color) => Container(
        color: color.withValues(alpha: 0.18),
        alignment: Alignment.center,
        child: Text(
          name.isEmpty ? '?' : String.fromCharCode(name.runes.first).toUpperCase(),
          style: TextStyle(color: color, fontSize: 28, fontWeight: FontWeight.w800),
        ),
      );

  // ---- tezkor ko'rsatkichlar: seriya, kunlik maqsad, jami ----
  Widget _quickStats(BuildContext context, AppTokens t, XpSummary s) {
    Widget tile({required Widget lead, required String big, required String small, VoidCallback? onTap}) => Expanded(
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
              decoration: profileCardDeco(t),
              child: Column(children: [
                SizedBox(height: 44, child: Center(child: lead)),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(big, style: TextStyle(color: t.tx, fontSize: 17, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 2),
                Text(small,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: TextStyle(color: t.mu, fontSize: 11.5, fontWeight: FontWeight.w600, height: 1.2)),
              ]),
            ),
          ),
        );

    final hot = s.currentStreak > 0;
    return Row(children: [
      tile(
        lead: Icon(Icons.local_fire_department_rounded, size: 40, color: hot ? t.gold : t.mu.withValues(alpha: 0.5)),
        big: '${s.currentStreak} kun',
        small: 'Seriya • eng uzun ${s.longestStreak}',
      ),
      const SizedBox(width: 10),
      tile(
        lead: GoalRing(
          size: 46,
          fraction: s.goal == 0 ? 0 : s.todayMinutes / s.goal,
          child: s.goalMetToday ? Icon(Icons.check_rounded, size: 20, color: t.ac) : null,
        ),
        big: '${s.todayMinutes} / ${s.goal} daq',
        small: 'Kunlik maqsad (o’zgartirish)',
        onTap: () => _editGoal(context, s.goal),
      ),
      const SizedBox(width: 10),
      tile(
        lead: Icon(Icons.timer_rounded, size: 38, color: t.ac),
        big: fmtMinutes(s.totalMinutes),
        small: '${s.sessionCount} ta seans',
      ),
    ]);
  }

  Future<void> _editGoal(BuildContext context, int current) {
    const options = [15, 25, 30, 45, 60, 90, 120, 180];
    return showAppModal<void>(
      context: context,
      title: 'Kunlik maqsad',
      child: Builder(builder: (ctx) {
        final t = ctx.tokens;
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Shu kuni kamida shuncha daqiqa fokus qilsangiz, seriyangiz (streak) davom etadi.',
              style: TextStyle(color: t.mu, fontSize: 13.5, height: 1.4)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in options)
              ChoiceChip(
                label: Text(fmtMinutes(m)),
                selected: m == current,
                onSelected: (_) {
                  ref.read(focusProvider).setDailyGoal(m);
                  Navigator.pop(ctx);
                },
              ),
          ]),
        ]);
      }),
    );
  }

  // ---- grafik ----
  Widget _chartCard(AppTokens t, XpSummary s) {
    final bars = s.barsFor(_period);
    final total = s.xpFor(_period);
    final empty = bars.every((v) => v == 0);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: profileCardDeco(t),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: Text(_periodTitle(), style: TextStyle(color: t.mu, fontSize: 13, fontWeight: FontWeight.w700))),
          Text('$total', style: TextStyle(color: t.tx, fontSize: 28, fontWeight: FontWeight.w800, height: 1)),
          const SizedBox(width: 4),
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text('ball', style: TextStyle(color: t.mu, fontSize: 12.5)),
          ),
        ]),
        const SizedBox(height: 12),
        if (empty)
          SizedBox(
            height: 150,
            child: Center(
              child: Text('Bu davrda hali ball yo’q.\nFokus seansini tugating!',
                  textAlign: TextAlign.center, style: TextStyle(color: t.mu, fontSize: 13.5, height: 1.4)),
            ),
          )
        else
          XpBarChart(values: bars, labels: _labels(s), highlight: _highlight(s)),
      ]),
    );
  }

  // ---- rekordlar ----
  Widget _records(AppTokens t, XpSummary s) {
    final rows = <(IconData, String, String)>[
      (Icons.hourglass_bottom_rounded, 'Eng uzun fokus sessiyasi', s.longestSession == 0 ? '—' : fmtMinutes(s.longestSession)),
      (
        Icons.wb_sunny_rounded,
        'Eng yaxshi kun',
        s.bestDay == null ? '—' : '${fmtMinutes(s.bestDayMinutes)} • ${fmtShortDate(s.bestDay!)}'
      ),
      (Icons.local_fire_department_rounded, 'Eng uzun seriya', '${s.longestStreak} kun'),
      (Icons.task_alt_rounded, 'Maqsad bajarilgan kunlar', '${s.goalDays} kun'),
      (Icons.cancel_outlined, 'Bekor qilingan seanslar', '${s.cancelCount} ta'),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: profileCardDeco(t),
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: 1, color: t.bd),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(children: [
              Icon(rows[i].$1, color: t.ac, size: 22),
              const SizedBox(width: 12),
              Expanded(child: Text(rows[i].$2, style: TextStyle(color: t.tx, fontSize: 14.5, fontWeight: FontWeight.w600))),
              Text(rows[i].$3, style: TextStyle(color: t.tx, fontSize: 14.5, fontWeight: FontWeight.w800)),
            ]),
          ),
        ],
      ]),
    );
  }

  // ---- qoidalar ----
  Widget _rules(AppTokens t, XpSummary s) {
    Widget line(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 6, right: 10),
              child: Container(width: 6, height: 6, decoration: BoxDecoration(color: t.ac, shape: BoxShape.circle)),
            ),
            Expanded(child: Text(text, style: TextStyle(color: t.tx, fontSize: 13.5, height: 1.4))),
          ]),
        );
    return Container(
      decoration: profileCardDeco(t),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: _rulesOpen,
          onExpansionChanged: (v) => _rulesOpen = v,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          iconColor: t.ac,
          collapsedIconColor: t.mu,
          title: Text('Ball, daraja va jarimalar',
              style: TextStyle(color: t.tx, fontWeight: FontWeight.w800, fontSize: 15)),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            line('Har bir muvaffaqiyatli fokus daqiqasi uchun 1 ball.'),
            line('Taymer sessiyasi to’liq tugasa +10 % bonus (25 daqiqa = 25 + 3 ball). Sekundomer sessiyasi bonus bermaydi.'),
            line('Sessiyani o’rtada bekor qilsangiz bonus yo’qoladi va rejadagi daqiqaning 20 % i (1–30 ball) ayiriladi. Birinchi daqiqada to’xtatsangiz jarima yo’q.'),
            line('Kunlik maqsad (${s.goal} daqiqa) bajarilsa seriya davom etadi; bir kun o’tkazib yuborilsa seriya 0 dan boshlanadi.'),
            line('Darajalar: ${[for (final l in kXpLevels) '${l.name} (${l.from}+)'].join(' → ')}.'),
            line('Hafta dushanbadan, oy 1-sanadan boshlanadi. Reytingda ballar sizning telefoningizdan yuboriladi.'),
          ],
        ),
      ),
    );
  }

  Widget _leaveButton(BuildContext context, AppTokens t) {
    final joined = ref.watch(leaderboardProvider.select((l) => l.joined));
    if (!joined) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Center(
        child: Wrap(spacing: 4, children: [
          TextButton.icon(
            onPressed: () => _rename(context),
            icon: const Icon(Icons.edit_rounded, size: 18),
            label: const Text('Laqabni o’zgartirish'),
          ),
          TextButton.icon(
            onPressed: () => _confirmLeave(context),
            style: TextButton.styleFrom(foregroundColor: t.rd),
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Reytingdan chiqish'),
          ),
        ]),
      ),
    );
  }

  Future<void> _rename(BuildContext context) async {
    final ctl = TextEditingController(text: ref.read(leaderboardProvider).nick);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Laqab'),
        content: TextField(controller: ctl, maxLength: 20, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Bekor qilish')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Saqlash')),
        ],
      ),
    );
    final text = ctl.text;
    ctl.dispose();
    if (ok != true) return;
    try {
      await ref.read(leaderboardProvider.notifier).rename(text);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> _confirmLeave(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reytingdan chiqasizmi?'),
        content: const Text('Laqabingiz va ballaringiz umumiy reytingdan o’chiriladi. Telefondagi ma’lumotlar saqlanib qoladi.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Bekor qilish')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Chiqish')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(leaderboardProvider.notifier).leave();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }
}
