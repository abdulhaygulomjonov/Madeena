// Profil: Do'stlar / Umumiy reyting bo'limi, reytingga qo'shilish va do'st qo'shish oynalari.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/widgets/modal_sheet.dart';
import 'leaderboard_service.dart';
import 'profile_state.dart';
import 'profile_widgets.dart';
import 'xp_engine.dart';

String _err(Object e) => e.toString().replaceFirst('Exception: ', '');

class LeaderboardSection extends ConsumerWidget {
  final XpSummary summary;
  final XpPeriod period;
  final bool global; // false: do'stlar, true: umumiy
  final ValueChanged<bool> onScopeChanged;
  final Future<void> Function({bool interactive}) onReload;
  const LeaderboardSection({
    super.key,
    required this.summary,
    required this.period,
    required this.global,
    required this.onScopeChanged,
    required this.onReload,
  });

  static const _medal = [Color(0xFFE0A526), Color(0xFF9AA4B2), Color(0xFFC8804E)];

  /// O'z qatorim hamisha mahalliy (eng yangi) ballar bilan ko'rsatiladi.
  LbRow _me(LbState lb) => LbRow(
        uid: 'me',
        nick: lb.nick,
        code: lb.code,
        xp: summary.totalXp,
        lvl: summary.levelIndex,
        streak: summary.currentStreak,
        per: summary.perMap(),
        isMe: true,
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final lb = ref.watch(leaderboardProvider);
    final ctl = ref.read(leaderboardProvider.notifier);

    if (!lb.joined) return _joinCard(context, t, lb, ctl);

    final key = periodId(period, summary.now);
    final raw = global ? lb.topRows : lb.friendRows;
    final loaded = raw != null && (!global || lb.topKey == key);

    final rows = <LbRow>[
      for (final r in (raw ?? const <LbRow>[])) if (!r.isMe) r,
      _me(lb),
    ]..sort((a, b) {
        final c = b.valueFor(key).compareTo(a.valueFor(key));
        return c != 0 ? c : a.nick.toLowerCase().compareTo(b.nick.toLowerCase());
      });
    // Umumiy reytingda faqat ball to'plaganlar ko'rsatiladi; men 50 talikdan tashqarida bo'lsam — oxirida.
    final shown = global ? rows.where((r) => r.valueFor(key) > 0 || r.isMe).toList() : rows;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: profileCardDeco(t),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: SegmentedTabs(
                labels: const ['Do’stlar', 'Umumiy'],
                index: global ? 1 : 0,
                onChanged: (i) => onScopeChanged(i == 1),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Do’st qo’shish',
              onPressed: () => showAddFriendSheet(context),
              icon: Icon(Icons.person_add_alt_1_rounded, color: t.ac),
            ),
          ]),
          const SizedBox(height: 10),
          if (lb.busy && !loaded)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3))),
            )
          else ...[
            if (lb.error != null) _errorBox(t, lb.error!),
            if (!global && lb.friends.isEmpty) _emptyFriends(context, t),
            for (var i = 0; i < shown.length; i++)
              _tile(context, ref, t, shown[i], i + 1, key),
            if (global && shown.length <= 1)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Bu davrda hali hech kim ball to’plamagan. Fokus seansini tugating — birinchi bo’ling!',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.mu, fontSize: 13),
                ),
              ),
          ],
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: Text(
                'Sizning kodingiz: ${LeaderboardService.prettyCode(lb.code)}',
                style: TextStyle(color: t.mu, fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              onPressed: lb.busy ? null : () => onReload(interactive: true),
              child: const Text('Yangilash'),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _errorBox(AppTokens t, String msg) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: t.rd.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(msg, style: TextStyle(color: t.rd, fontSize: 12.5, fontWeight: FontWeight.w600)),
      );

  Widget _emptyFriends(BuildContext context, AppTokens t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: t.bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: t.bd)),
          child: Row(children: [
            Icon(Icons.group_add_rounded, color: t.ac),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Hozircha faqat siz. Do’stingizning kodini kiriting yoki o’z kodingizni yuboring.',
                style: TextStyle(color: t.mu, fontSize: 13),
              ),
            ),
          ]),
        ),
      );

  Widget _tile(BuildContext context, WidgetRef ref, AppTokens t, LbRow r, int rank, String key) {
    final lvl = kXpLevels[r.lvl.clamp(0, kXpLevels.length - 1).toInt()];
    final v = r.valueFor(key);
    final isFriend = !r.isMe && ref.read(leaderboardProvider).friends.any((f) => f.uid == r.uid);
    final medal = rank >= 1 && rank <= 3 && v > 0 ? _medal[rank - 1] : null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: isFriend ? () => _confirmRemove(context, ref, r) : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: r.isMe ? t.ac.withValues(alpha: 0.10) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: r.isMe ? t.ac.withValues(alpha: 0.5) : Colors.transparent),
        ),
        child: Row(children: [
          SizedBox(
            width: 30,
            child: medal != null
                ? Icon(Icons.emoji_events_rounded, color: medal, size: 24)
                : Text(
                    v > 0 || r.isMe ? '$rank' : '–',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: t.mu, fontWeight: FontWeight.w800, fontSize: 14),
                  ),
          ),
          const SizedBox(width: 6),
          LevelAvatar(letter: r.nick.isEmpty ? '?' : String.fromCharCode(r.nick.runes.first).toUpperCase(), color: Color(lvl.color), size: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                r.isMe ? '${r.nick} (siz)' : r.nick,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: t.tx, fontWeight: FontWeight.w800, fontSize: 15),
              ),
              Row(children: [
                Text(lvl.name, style: TextStyle(color: Color(lvl.color), fontSize: 12, fontWeight: FontWeight.w700)),
                if (r.streak > 0) ...[
                  const SizedBox(width: 8),
                  Icon(Icons.local_fire_department_rounded, size: 14, color: t.gold),
                  Text('${r.streak}', style: TextStyle(color: t.mu, fontSize: 12, fontWeight: FontWeight.w700)),
                ],
              ]),
            ]),
          ),
          Text('$v', style: TextStyle(color: t.tx, fontWeight: FontWeight.w800, fontSize: 17)),
          const SizedBox(width: 3),
          Text('ball', style: TextStyle(color: t.mu, fontSize: 12)),
        ]),
      ),
    );
  }

  Future<void> _confirmRemove(BuildContext context, WidgetRef ref, LbRow r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${r.nick} do’stlardan o’chirilsinmi?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Bekor qilish')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('O’chirish')),
        ],
      ),
    );
    if (ok == true) await ref.read(leaderboardProvider.notifier).removeFriend(r.uid);
  }

  Widget _joinCard(BuildContext context, AppTokens t, LbState lb, LeaderboardController ctl) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: profileCardDeco(t),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.leaderboard_rounded, color: t.ac, size: 30),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Do’stlar bilan raqobatlashing',
                style: TextStyle(color: t.tx, fontWeight: FontWeight.w800, fontSize: 17)),
          ),
        ]),
        const SizedBox(height: 8),
        Text(
          'Bugungi, haftalik va oylik reytingda do’stlaringiz hamda boshqa foydalanuvchilar bilan solishtiring. '
          'Reytingda faqat laqabingiz, daraja va ballaringiz ko’rinadi — emailingiz ko’rinmaydi. '
          'Istalgan payt reytingdan chiqib, ma’lumotlarni o’chirib tashlashingiz mumkin.',
          style: TextStyle(color: t.mu, fontSize: 13.5, height: 1.4),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: lb.busy ? null : () => showJoinSheet(context),
          icon: const Icon(Icons.login_rounded),
          label: const Text('Google bilan qo’shilish'),
        ),
        if (lb.error != null) ...[
          const SizedBox(height: 8),
          _errorBox(t, lb.error!),
        ],
      ]),
    );
  }
}

/// Laqab kiritib reytingga qo'shilish.
Future<void> showJoinSheet(BuildContext context) {
  return showAppModal<void>(context: context, title: 'Reytingga qo’shilish', child: const _JoinSheet());
}

class _JoinSheet extends ConsumerStatefulWidget {
  const _JoinSheet();
  @override
  ConsumerState<_JoinSheet> createState() => _JoinSheetState();
}

class _JoinSheetState extends ConsumerState<_JoinSheet> {
  late final TextEditingController _c;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final lb = ref.read(leaderboardProvider);
    _c = TextEditingController(text: lb.nick);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    try {
      await ref.read(leaderboardProvider.notifier).join(_c.text);
      nav.pop();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_err(e))));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Boshqalarga ko’rinadigan laqabingizni yozing (2–20 belgi). Ism-familiya yoki email yozish shart emas.',
          style: TextStyle(color: t.mu, fontSize: 13.5, height: 1.4)),
      const SizedBox(height: 12),
      TextField(
        controller: _c,
        maxLength: 20,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'Laqab', border: OutlineInputBorder()),
      ),
      const SizedBox(height: 6),
      FilledButton(
        onPressed: _busy ? null : _go,
        child: _busy
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
            : const Text('Qo’shilish'),
      ),
    ]);
  }
}

/// O'z kodim (nusxalash/yuborish) va do'st kodini kiritish oynasi.
Future<void> showAddFriendSheet(BuildContext context) {
  return showAppModal<void>(context: context, title: 'Do’st qo’shish', child: const _AddFriendSheet());
}

class _AddFriendSheet extends ConsumerStatefulWidget {
  const _AddFriendSheet();
  @override
  ConsumerState<_AddFriendSheet> createState() => _AddFriendSheetState();
}

class _AddFriendSheetState extends ConsumerState<_AddFriendSheet> {
  final _c = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    try {
      await ref.read(leaderboardProvider.notifier).addFriend(_c.text);
      nav.pop();
      messenger.showSnackBar(const SnackBar(content: Text('Do’st qo’shildi')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_err(e))));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final lb = ref.watch(leaderboardProvider);
    final pretty = LeaderboardService.prettyCode(lb.code);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Sizning kodingiz', style: TextStyle(color: t.mu, fontSize: 13, fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: t.bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: t.bd)),
        child: Row(children: [
          Expanded(
            child: SelectableText(
              pretty,
              style: TextStyle(color: t.tx, fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 2),
            ),
          ),
          IconButton(
            tooltip: 'Nusxalash',
            icon: Icon(Icons.copy_rounded, color: t.ac),
            onPressed: () async {
              final m = ScaffoldMessenger.of(context);
              await Clipboard.setData(ClipboardData(text: pretty));
              m.showSnackBar(const SnackBar(content: Text('Kod nusxalandi')));
            },
          ),
          IconButton(
            tooltip: 'Yuborish',
            icon: Icon(Icons.share_rounded, color: t.ac),
            onPressed: () => Share.share('Madeena ilovasida fokus reytingida do’stim bo’ling! Mening kodim: $pretty'),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      Text('Do’stingizning kodi', style: TextStyle(color: t.mu, fontSize: 13, fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      TextField(
        controller: _c,
        textCapitalization: TextCapitalization.characters,
        decoration: const InputDecoration(hintText: 'XXXXX-XXXXX', border: OutlineInputBorder()),
      ),
      const SizedBox(height: 10),
      FilledButton(
        onPressed: _busy ? null : _add,
        child: _busy
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
            : const Text('Qo’shish'),
      ),
    ]);
  }
}
