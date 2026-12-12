import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../app/l10n/strings_ui.dart';

class _PermStep {
  final String key;
  final IconData icon;
  final String title;
  final String why;
  final String action;
  const _PermStep(this.key, this.icon, this.title, this.why, {this.action = 'Ruxsat berish'});
}

/// Ruxsatlar tartibi. Kalit `NativeApi.permState()` qaytaradigan nom bilan bir xil.
const _steps = <_PermStep>[
  _PermStep(
    'notif',
    Icons.notifications_active_outlined,
    'Bildirishnomalar',
    'Eslatma, vazifa va namoz vaqtlari haqida o’z vaqtida xabar berish uchun.',
  ),
  _PermStep(
    'overlay',
    Icons.layers_outlined,
    'Boshqa ilovalar ustida ko’rsatish',
    'Yordamchi tugma boshqa ilovalar ustida ham ko’rinishi uchun.',
  ),
  _PermStep(
    'a11y',
    Icons.accessibility_new_rounded,
    'Maxsus imkoniyatlar',
    'Ro’yxatdan “Madeena yordamchi tugma” xizmatini topib yoqing. '
        'Tugma ekranni qulflash va oxirgi ilovalarni ochish uchun kerak.',
    action: 'Sozlamalarni ochish',
  ),
  _PermStep(
    'media',
    Icons.photo_library_outlined,
    'Rasm va media fayllar',
    'Yaqinda olingan rasm va fayllarni yordamchi panelda ko’rsatish uchun.',
  ),
  _PermStep(
    'battery',
    Icons.battery_charging_full_rounded,
    'Batareya cheklovidan chiqarish',
    'Telefon ilovani fonda o’chirib qo’ymasligi va eslatmalar kechikmasligi uchun.',
  ),
  _PermStep(
    'auto',
    Icons.rocket_launch_outlined,
    'Avtomatik ishga tushish',
    'Telefon qayta yonganda eslatmalar tiklanishi uchun ilovaga avto-ishga tushishga ruxsat bering.',
    action: 'Sozlamalarni ochish',
  ),
];

/// Ilovaga har safar kirilganda yetishmayotgan ruxsatlarni BIRIN-KETIN so'raydi.
/// Berilgan ruxsat qayta so'ralmaydi; o'chiq qolgani keyingi kirishda yana so'raladi.
/// "Keyinroq" bosilsa, shu seans davomida o'sha ruxsat o'tkazib yuboriladi.
class PermissionGate extends ConsumerStatefulWidget {
  const PermissionGate({super.key});

  @override
  ConsumerState<PermissionGate> createState() => _PermissionGateState();
}

class _PermissionGateState extends ConsumerState<PermissionGate> with WidgetsBindingObserver {
  final Set<String> _skipped = {};
  List<String> _missing = const [];
  int _total = 0;
  bool _first = true;
  bool _checking = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    // Sozlamalardan qaytganda yoki tizim oynasi yopilganda holatni yangilab turadi.
    _poll = Timer.periodic(const Duration(milliseconds: 1200), (_) {
      if (_missing.any((k) => !_skipped.contains(k))) _check();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    if (_checking) return;
    _checking = true;
    try {
      final s = await ref.read(nativeChannelProvider).permState();
      if (!mounted) return;
      final miss = [
        for (final st in _steps)
          if (s[st.key] == false) st.key, // kalit yo'q (Android emas / kerak emas) = so'ralmaydi
      ];
      final changed = miss.length != _missing.length || !miss.every(_missing.contains);
      if (_first) {
        _total = miss.length;
        _first = false;
      }
      if (changed) setState(() => _missing = miss);
    } finally {
      _checking = false;
    }
  }

  _PermStep? get _current {
    for (final st in _steps) {
      if (_missing.contains(st.key) && !_skipped.contains(st.key)) return st;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final cur = _current;
    if (cur == null) return const SizedBox.shrink();
    final t = context.tokens;
    final left = _missing.where((k) => !_skipped.contains(k)).length;
    final step = (_total - left + 1).clamp(1, _total < 1 ? 1 : _total);

    return Positioned.fill(
      child: Material(
        color: t.bg,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                Center(
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: t.ac.withValues(alpha: 0.14),
                      border: Border.all(color: t.ac.withValues(alpha: 0.35)),
                    ),
                    child: Icon(cur.icon, size: 44, color: t.ac),
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  'Ruxsat $step / $_total',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.mu, fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Text(
                  cur.title,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.tx, fontWeight: FontWeight.w800, fontSize: 22),
                ),
                const SizedBox(height: 12),
                Text(
                  cur.why,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.mu, fontSize: 15, height: 1.45),
                ),
                const Spacer(),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: t.ac,
                    foregroundColor: t.onAc,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  ),
                  onPressed: () => ref.read(nativeChannelProvider).perm(cur.key),
                  child: Text(cur.action, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => setState(() => _skipped.add(cur.key)),
                  child: Text(UiStr.sKeyinroq, style: TextStyle(color: t.mu, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
