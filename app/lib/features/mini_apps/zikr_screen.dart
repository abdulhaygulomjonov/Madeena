import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/prefs_store.dart';
import '../../app/l10n/strings_ui.dart';

class ZikrScreen extends ConsumerStatefulWidget {
  const ZikrScreen({super.key});

  @override
  ConsumerState<ZikrScreen> createState() => _ZikrScreenState();
}

class _ZikrScreenState extends ConsumerState<ZikrScreen> with WidgetsBindingObserver {
  StreamSubscription<dynamic>? _evSub;
  int _count = 0;
  int _total = 0;
  int _target = 33;
  String _selected = 'Subhanalloh';

  static const _presets = [
    'Subhanalloh',
    'Alhamdulillah',
    'Allohu akbar',
    'Astag’firulloh',
    'Laa ilaaha illalloh',
  ];

  @override
  void initState() {
    super.initState();
    final sp = ref.read(prefsStoreProvider);
    _total = int.tryParse(sp.getString('zk-total') ?? '0') ?? 0;
    _count = int.tryParse(sp.getString('zk-count') ?? '0') ?? 0;
    _target = int.tryParse(sp.getString('zk-target') ?? '33') ?? 33;
    _selected = sp.getString('zk-sel') ?? _selected;
    WidgetsBinding.instance.addObserver(this);
    _evSub = nativeEvents.listen((raw) {
      if (raw is Map && raw['type']?.toString() == 'zkPoll') _absorbNative();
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
    setState(() {
      _count = (_count + n) % (_target + 1);
      _total += n;
    });
    ref.read(prefsStoreProvider).setString('zk-total', '$_total');
    _remember();
  }

  void _remember() {
    final sp = ref.read(prefsStoreProvider);
    sp.setString('zk-count', '$_count');
    sp.setString('zk-target', '$_target');
    sp.setString('zk-sel', _selected);
  }

  void _tap() {
    if (ref.read(prefsProvider).vibe) {
      HapticFeedback.lightImpact();
    }
    setState(() {
      _count = (_count + 1) % (_target + 1);
      _total++;
    });
    ref.read(prefsStoreProvider).setString('zk-total', '$_total');
    _remember();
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
              children: _presets.map((p) {
                final sel = _selected == p;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(p),
                    selected: sel,
                    selectedColor: t.ac,
                    labelStyle: TextStyle(color: sel ? t.onAc : t.tx, fontWeight: FontWeight.w700),
                    onSelected: (_) {
                      setState(() {
                        _selected = p;
                        _count = 0;
                      });
                      _remember();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _StatPill(label: UiStr.sJami, value: '$_total'),
              _StatPill(label: UiStr.sMaqsad, value: '$_target'),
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
                  Text(
                    _selected,
                    style: TextStyle(color: t.mu, fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
          ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  setState(() => _count = 0);
                  _remember();
                },
                icon: Icon(Icons.refresh_rounded, color: t.ac),
                label: Text(UiStr.sNolgaTushirish, style: TextStyle(color: t.tx)),
              ),
              const SizedBox(width: 12),
              OutlinedButton(
                onPressed: () {
                  setState(() => _target = _target == 33 ? 99 : (_target == 99 ? 100 : 33));
                  _remember();
                },
                child: Text('Maqsad: $_target', style: TextStyle(color: t.tx)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  const _StatPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: t.bd),
      ),
      child: Text('$label: $value', style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
    );
  }
}
