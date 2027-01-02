import '../../core/models/keys.dart';
import '../../core/widgets/tappable.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/app_log.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/prefs_store.dart';
import '../../app/l10n/strings_ui.dart';
part 'zikr_dialogs.dart';
part 'zikr_widgets.dart';

class ZikrScreen extends ConsumerStatefulWidget {
  const ZikrScreen({super.key});

  @override
  ConsumerState<ZikrScreen> createState() => _ZikrScreenState();
}

class _ZikrScreenState extends ConsumerState<ZikrScreen> with WidgetsBindingObserver {
  StreamSubscription<Object?>? _evSub;

  int _count = 0;
  int _total = 0;
  int _today = 0;
  int _target = 33;
  String _day = '';
  String _selected = 'Subhanalloh';
  List<String> _list = List<String>.from(_presets);

  static const _presets = [
    'Subhanalloh',
    'Alhamdulillah',
    'Allohu akbar',
    'Astag’firulloh',
    'Laa ilaaha illalloh',
  ];
  static const _fixedTargets = [33, 99, 100];

  static int _int(String? s, int d) => int.tryParse(s ?? '') ?? d;

  static String _dayKey() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  /// Kun almashgan bo'lsa "Bugun" hisobi nolga tushadi.
  void _rollDay() {
    final k = _dayKey();
    if (_day != k) {
      _day = k;
      _today = 0;
    }
  }

  @override
  void initState() {
    super.initState();
    final sp = ref.read(prefsStoreProvider);
    _total = _int(sp.getString('zk-total'), 0);
    _count = _int(sp.getString('zk-count'), 0);
    _target = _int(sp.getString('zk-target'), 33);
    if (_target < 1) _target = 33;
    _selected = sp.getString('zk-sel') ?? _selected;
    _day = sp.getString('zk-day') ?? '';
    _today = _int(sp.getString('zk-today'), 0);
    final raw = sp.getString('zk-list');
    if (raw != null && raw.isNotEmpty) {
      try {
        final d = jsonDecode(raw);
        if (d is List) {
          final l = d.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
          if (l.isNotEmpty) _list = l;
        }
      } catch (caughtError, caughtStack) {
        AppLog.error(caughtError, caughtStack, 'zikr_screen');
      }
    }
    if (!_list.contains(_selected)) {
      _selected = _list.first;
      _count = 0;
    }
    if (_count > _target) _count = 0;
    _rollDay();

    WidgetsBinding.instance.addObserver(this);
    _evSub = nativeEvents.listen((raw) {
      if (raw is Map && raw[K.type]?.toString() == 'zkPoll') _absorbNative();
    });
    _absorbNative();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _evSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _absorbNative();
  }

  /// Qora oynada (ovoz tugmasi x3) sanalgan zikrlarni shu yerga qo'shadi.
  Future<void> _absorbNative() async {
    final n = await ref.read(nativeChannelProvider).zkTake();
    if (n <= 0 || !mounted) return;
    _add(n);
  }

  /// [list] — ro'yxat o'zgarmagan bo'lsa yozilmaydi (sinxron kelgani bosilmasin).
  void _save({bool list = true}) {
    final sp = ref.read(prefsStoreProvider);
    sp.setString('zk-today', '$_today');
    sp.setString('zk-day', _day);
    sp.setString('zk-count', '$_count');
    sp.setString('zk-target', '$_target');
    sp.setString('zk-sel', _selected);
    if (list) sp.setString('zk-list', jsonEncode(_list));
  }

  void _add(int n) {
    setState(() {
      _rollDay();
      _count = (_count + n) % (_target + 1);
      // Sinxron jami sonni o'zgartirgan bo'lishi mumkin: diskdagisiga qo'shamiz.
      final sp = ref.read(prefsStoreProvider);
      _total = _int(sp.getString('zk-total'), _total) + n;
      sp.setString('zk-total', '$_total');
      // Alohida zikrlar bo'yicha qurilma hissasi sync'da mustaqil birlashtiriladi.
      Map<String, int> perZikr;
      try {
        final decoded = jsonDecode(sp.getString('zk-per-own') ?? '{}');
        perZikr = decoded is Map
            ? {for (final e in decoded.entries) '${e.key}': (e.value is num ? (e.value as num).toInt() : int.tryParse('${e.value}') ?? 0)}
            : <String, int>{};
      } catch (e, st) {
        AppLog.error(e, st, 'zikr.per_own');
        perZikr = <String, int>{};
      }
      perZikr[_selected] = (perZikr[_selected] ?? 0) + n;
      sp.setString('zk-per-own', jsonEncode(perZikr));
      Map<String, int> pendingPerZikr;
      try {
        final decodedPending = jsonDecode(sp.getString('zk-per-pending') ?? '{}');
        pendingPerZikr = decodedPending is Map
            ? {for (final e in decodedPending.entries) '${e.key}': (e.value is num ? (e.value as num).toInt() : int.tryParse('${e.value}') ?? 0)}
            : <String, int>{};
      } catch (e, st) {
        AppLog.error(e, st, 'zikr.per_pending');
        pendingPerZikr = <String, int>{};
      }
      pendingPerZikr[_selected] = (pendingPerZikr[_selected] ?? 0) + n;
      sp.setString('zk-per-pending', jsonEncode(pendingPerZikr));
      final pendingTotal = _int(sp.getString('zk-pending'), 0) + n;
      sp.setString('zk-pending', '$pendingTotal');
      _today += n;
    });
    _save(list: false);
  }

  void _tap() {
    if (ref.read(prefsProvider).vibe) {
      HapticFeedback.lightImpact();
    }
    _add(1);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final p in _list)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onLongPress: () => _chipMenu(p),
                      child: ChoiceChip(
                        label: Text(p),
                        selected: _selected == p,
                        selectedColor: t.ac,
                        labelStyle: TextStyle(
                          color: _selected == p ? t.onAc : t.tx,
                          fontWeight: FontWeight.w700,
                        ),
                        onSelected: (_) {
                          setState(() {
                            _selected = p;
                            _count = 0;
                          });
                          _save();
                        },
                      ),
                    ),
                  ),
                ActionChip(
                  avatar: Icon(Icons.add_rounded, color: t.ac),
                  label: Text('Qo’shish', style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                  onPressed: _addZikr,
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tahrirlash yoki o’chirish uchun zikr nomini bosib turing',
            style: TextStyle(color: t.mu, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              _StatPill(label: 'Bugun', value: '$_today'),
              _StatPill(
                label: UiStr.sJami,
                value: '$_total',
                icon: Icons.refresh_rounded,
                onTap: _resetTotal,
              ),
              _StatPill(label: UiStr.sMaqsad, value: '$_target', onTap: _pickTarget),
            ],
          ),
          const Spacer(),
          Semantics(
            button: true,
            label: StringsUz.a11yZikrSanash,
            child: GestureDetector(
              onTap: _tap,
              child: Container(
                width: 220,
                height: 220,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.card,
                  shape: BoxShape.circle,
                  border: Border.all(color: t.ac, width: 4),
                  boxShadow: t.cardShadow,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$_count',
                      style: TextStyle(
                        color: t.tx,
                        fontSize: 56,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Text(
                        _selected,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: t.mu, fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Spacer(),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  setState(() => _count = 0);
                  _save();
                },
                icon: Icon(Icons.refresh_rounded, color: t.ac),
                label: Text(UiStr.sNolgaTushirish, style: TextStyle(color: t.tx)),
              ),
              OutlinedButton(
                onPressed: _pickTarget,
                child: Text('Maqsad: $_target', style: TextStyle(color: t.tx)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

