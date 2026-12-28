// Profil: ball hisobi (provider) va reyting holati (do'stlar, umumiy, yuklash/sinxron).
import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_log.dart';
import '../../core/storage/prefs_store.dart';
import '../focus/focus_store.dart';
import '../promo/promo_service.dart';
import 'leaderboard_service.dart';
import 'xp_engine.dart';

/// Joriy Fokus ma'lumotlaridan hisoblangan ball/seriya/rekordlar. Ekran ochilganda yangidan hisoblanadi.
final xpSummaryProvider = Provider.autoDispose<XpSummary>((ref) {
  final f = ref.watch(focusProvider);
  return XpEngine.compute(sessions: f.sessions, cancels: f.cancels, goal: f.dailyGoal);
});

final leaderboardServiceProvider = Provider<LeaderboardService>((ref) {
  return LeaderboardService(ref.watch(promoServiceProvider));
});

class FriendRef {
  final String uid, nick;
  const FriendRef(this.uid, this.nick);
  Map<String, dynamic> toJson() => {'u': uid, 'n': nick};
}

class LbState {
  final bool joined;
  final String nick, code;
  final List<FriendRef> friends;
  final bool busy;
  final String? error;
  final List<LbRow>? friendRows; // null — hali yuklanmagan
  final List<LbRow>? topRows;
  final String topKey;

  const LbState({
    this.joined = false,
    this.nick = '',
    this.code = '',
    this.friends = const [],
    this.busy = false,
    this.error,
    this.friendRows,
    this.topRows,
    this.topKey = '',
  });

  LbState copyWith({
    bool? joined,
    String? nick,
    String? code,
    List<FriendRef>? friends,
    bool? busy,
    String? error,
    bool clearError = false,
    List<LbRow>? friendRows,
    List<LbRow>? topRows,
    String? topKey,
  }) =>
      LbState(
        joined: joined ?? this.joined,
        nick: nick ?? this.nick,
        code: code ?? this.code,
        friends: friends ?? this.friends,
        busy: busy ?? this.busy,
        error: clearError ? null : (error ?? this.error),
        friendRows: friendRows ?? this.friendRows,
        topRows: topRows ?? this.topRows,
        topKey: topKey ?? this.topKey,
      );
}

String _msg(Object e) => e.toString().replaceFirst('Exception: ', '');

class LeaderboardController extends StateNotifier<LbState> {
  final Ref _ref;
  Timer? _debounce;
  String _lastSig = '';

  static const _kJoined = 'pf-joined';
  static const _kNick = 'pf-nick';
  static const _kCode = 'pf-code';
  static const _kFriends = 'pf-friends';

  LeaderboardController(this._ref) : super(const LbState()) {
    final p = _ref.read(prefsStoreProvider);
    final friends = <FriendRef>[];
    try {
      final raw = jsonDecode(p.getString(_kFriends) ?? '[]');
      if (raw is List) {
        for (final e in raw) {
          if (e is Map && '${e['u']}'.isNotEmpty) friends.add(FriendRef('${e['u']}', '${e['n'] ?? ''}'));
        }
      }
    } catch (err, stack) {
      AppLog.error(err, stack, 'leaderboard');
    }
    state = LbState(
      joined: p.getString(_kJoined) == '1',
      nick: p.getString(_kNick) ?? '',
      code: p.getString(_kCode) ?? '',
      friends: friends,
    );
  }

  PrefsStore get _prefs => _ref.read(prefsStoreProvider);
  LeaderboardService get _svc => _ref.read(leaderboardServiceProvider);

  Future<void> _saveFriends(List<FriendRef> list) =>
      _prefs.setString(_kFriends, jsonEncode([for (final f in list) f.toJson()])).then((_) {});

  /// Reytingga qo'shilish: Google bilan kirish, laqab va ballni yozish.
  Future<void> join(String nick) async {
    final n = nick.trim();
    if (n.length < 2 || n.length > 20) throw Exception('Laqab 2–20 belgi bo’lsin');
    state = state.copyWith(busy: true, clearError: true);
    try {
      final uid = await _svc.signIn();
      await _prefs.setString(_kNick, n);
      await _prefs.setString(_kCode, LeaderboardService.codeFor(uid));
      await _prefs.setString(_kJoined, '1');
      state = state.copyWith(joined: true, nick: n, code: LeaderboardService.codeFor(uid));
      await _publish(force: true);
      await loadFriends();
    } catch (e, st) {
      AppLog.error(e, st, 'leaderboard');
      state = state.copyWith(busy: false, error: _msg(e));
      rethrow;
    }
    state = state.copyWith(busy: false);
  }

  Future<void> rename(String nick) async {
    final n = nick.trim();
    if (n.length < 2 || n.length > 20) throw Exception('Laqab 2–20 belgi bo’lsin');
    await _prefs.setString(_kNick, n);
    state = state.copyWith(nick: n);
    await _publish(force: true);
    await loadFriends();
  }

  /// Reytingdan chiqish: ochiq yozuv o'chiriladi, do'stlar ro'yxati telefonda qoladi.
  Future<void> leave() async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      await _svc.leave();
      await _prefs.remove(_kJoined);
      _lastSig = '';
      state = LbState(
        joined: false,
        nick: state.nick,
        code: state.code,
        friends: state.friends,
      );
    } catch (e, st) {
      AppLog.error(e, st, 'leaderboard');
      state = state.copyWith(busy: false, error: _msg(e));
      rethrow;
    }
  }

  Future<void> _publish({bool force = false}) async {
    final s = _ref.read(xpSummaryProvider);
    final sig = '${state.nick}|${s.totalXp}|${s.levelIndex}|${s.currentStreak}|${s.perMap()}';
    if (!force && sig == _lastSig) return;
    await _svc.publish(nick: state.nick, s: s);
    _lastSig = sig;
  }

  /// Fokus ma'lumotlari o'zgarganda (seans tugadi/bekor qilindi) — biroz kutib, ballarni yuboradi.
  void scheduleUpload() {
    if (!state.joined) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 20), () async {
      try {
        await _publish();
      } catch (e, st) {
        AppLog.error(e, st, 'leaderboard');
      }
    });
  }

  /// Do'stlar ro'yxatini yangilaydi (avval o'z ballarimni yuboradi).
  Future<void> loadFriends({bool interactive = false}) async {
    if (!state.joined) return;
    state = state.copyWith(busy: true, clearError: true);
    try {
      await _svc.signIn(interactive: interactive);
      await _publish();
      final rows = await _svc.fetchFriends([for (final f in state.friends) f.uid]);
      // Do'stlarning laqabi o'zgargan bo'lsa, mahalliy ro'yxatni yangilaymiz.
      final names = {for (final r in rows) r.uid: r.nick};
      final upd = [for (final f in state.friends) FriendRef(f.uid, names[f.uid] ?? f.nick)];
      state = state.copyWith(friendRows: rows, friends: upd, busy: false);
      await _saveFriends(upd);
    } catch (e, st) {
      AppLog.error(e, st, 'leaderboard');
      state = state.copyWith(busy: false, error: _msg(e));
    }
  }

  /// Umumiy reyting (tanlangan davr bo'yicha eng yaxshi 50 ta).
  Future<void> loadTop(XpPeriod period, {bool interactive = false}) async {
    if (!state.joined) return;
    final key = periodId(period, DateTime.now());
    state = state.copyWith(busy: true, clearError: true, topKey: key);
    try {
      await _svc.signIn(interactive: interactive);
      await _publish();
      final rows = await _svc.fetchTop(key);
      state = state.copyWith(topRows: rows, busy: false, topKey: key);
    } catch (e, st) {
      AppLog.error(e, st, 'leaderboard');
      state = state.copyWith(busy: false, error: _msg(e));
    }
  }

  /// Do'st kodi bilan qo'shish. Xato bo'lsa tushunarli matn bilan Exception tashlaydi.
  Future<void> addFriend(String rawCode) async {
    final code = LeaderboardService.normalizeCode(rawCode);
    if (code == null) throw Exception('Kod noto’g’ri: 10 ta belgi (0–9, A–F) kiriting');
    if (code == state.code) throw Exception('Bu sizning o’z kodingiz');
    state = state.copyWith(busy: true, clearError: true);
    try {
      final row = await _svc.findByCode(code);
      if (row == null) throw Exception('Bunday kodli foydalanuvchi topilmadi');
      if (state.friends.any((f) => f.uid == row.uid)) throw Exception('${row.nick} allaqachon do’stlaringizda');
      final list = [...state.friends, FriendRef(row.uid, row.nick)];
      await _saveFriends(list);
      state = state.copyWith(friends: list, busy: false);
      await loadFriends();
    } catch (e, st) {
      AppLog.error(e, st, 'leaderboard');
      state = state.copyWith(busy: false);
      rethrow;
    }
  }

  Future<void> removeFriend(String uid) async {
    final list = [for (final f in state.friends) if (f.uid != uid) f];
    await _saveFriends(list);
    final rows = state.friendRows;
    state = state.copyWith(
      friends: list,
      friendRows: rows == null ? null : [for (final r in rows) if (r.uid != uid) r],
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}

final leaderboardProvider = StateNotifierProvider<LeaderboardController, LbState>((ref) {
  final c = LeaderboardController(ref);
  ref.listen<FocusStore>(focusProvider, (_, __) => c.scheduleUpload());
  return c;
});
