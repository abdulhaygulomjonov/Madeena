import '../../core/models/keys.dart';
import '../../core/security/pin_hash.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/router.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/prefs_store.dart';

class PinLockScreen extends ConsumerStatefulWidget {
  final bool setupMode;
  final String? expectedPin;
  final ValueChanged<String>? onPinSet;

  /// Berilsa, ekran faqat joriy PINni tasdiqlash uchun ishlaydi (biometriyasiz).
  final VoidCallback? onVerified;

  const PinLockScreen({
    super.key,
    this.setupMode = false,
    this.expectedPin,
    this.onPinSet,
    this.onVerified,
  });

  @override
  ConsumerState<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends ConsumerState<PinLockScreen> {

  String _pin = '';
  String _firstPin = '';
  bool _error = false;
  bool _bioAvail = false;
  // Xato urinishlar va blokirovka ilova qayta ochilsa ham saqlanadi (aylanib o'tib bo'lmaydi).
  static const _kFails = 'g-pin-fails';
  static const _kLockUntil = 'g-pin-lock';
  static const _kLockElapsed = 'g-pin-lock-el';
  static const _kLockBoot = 'g-pin-lock-boot';
  int _fails = 0;
  DateTime? _lockedUntil;
  bool _busy = false;
  // Zaxiradan boshqa qurilmaga tiklanganda Keystore kaliti yo'q: eski PIN tekshirib bo'lmaydi.
  bool _recovery = false;
  bool _ownerOk = false; // tiklashda telefon qulfi tasdiqlandimi
  String? _ownerError;
  StreamSubscription? _bioSub;

  @override
  void initState() {
    super.initState();
    _loadLockState();
    _checkElapsedLock();
    // Tasdiqlash rejimida tiklash (yangi PIN o'rnatish) va biometriya yo'q:
    // ikkalasi ham joriy PINni bilmasdan o'tishga yo'l ochardi.
    if (widget.onVerified != null) return;
    _checkKeystoreLoss();
    _checkBio();
    _bioSub = nativeEvents.listen((raw) {
      if (raw is Map && raw[K.type] == 'lkBio' && raw[K.ok] == true) {
        _clearLockState();
        ref.read(navProvider.notifier).setUnlocked(true);
      }
    });
  }

  @override
  void dispose() {
    _bioSub?.cancel();
    super.dispose();
  }

  void _loadLockState() {
    final prefs = ref.read(prefsStoreProvider);
    _fails = int.tryParse(prefs.getString(_kFails) ?? '') ?? 0;
    final until = int.tryParse(prefs.getString(_kLockUntil) ?? '');
    if (until != null) _lockedUntil = DateTime.fromMillisecondsSinceEpoch(until);
  }

  /// Har 5 ta xato urinishdan keyin kutish ikki baravar oshadi: 30 s, 60 s, 2 min ... eng ko'pi 1 soat.
  /// Soat oldinga surilsa ham blokirovka saqlanadi.
  Future<void> _checkElapsedLock() async {
    final savedBoot = int.tryParse(ref.read(prefsStoreProvider).getString(_kLockBoot) ?? '');
    if (savedBoot != null && _fails >= 5 && _fails % 5 == 0) {
      final boot = await ref.read(nativeChannelProvider).bootCount();
      if (!mounted) return;
      if (boot != null && boot != savedBoot) {
        // Qayta yoqilgan: soatga ishonmaymiz, kutish boshidan boshlanadi.
        final delay = _lockDelay(_fails);
        final until = DateTime.now().add(delay);
        setState(() => _lockedUntil = until);
        await ref.read(prefsStoreProvider).setString(_kLockUntil, '${until.millisecondsSinceEpoch}');
        await _saveElapsedLock(delay);
        return;
      }
    }
    final until = int.tryParse(ref.read(prefsStoreProvider).getString(_kLockElapsed) ?? '');
    if (until == null) return;
    final now = await ref.read(nativeChannelProvider).elapsed();
    if (now == null || !mounted) return;
    final left = until - now;
    if (left <= 0 || left > 3600000) return;
    final wall = DateTime.now().add(Duration(milliseconds: left));
    if (_lockedUntil == null || wall.isAfter(_lockedUntil!)) setState(() => _lockedUntil = wall);
  }

  Future<void> _saveElapsedLock(Duration delay) async {
    final prefs = ref.read(prefsStoreProvider);
    final now = await ref.read(nativeChannelProvider).elapsed();
    if (now != null) await prefs.setString(_kLockElapsed, '${now + delay.inMilliseconds}');
    final boot = await ref.read(nativeChannelProvider).bootCount();
    if (boot != null) await prefs.setString(_kLockBoot, '$boot');
  }

  Duration _lockDelay(int fails) {
    final step = (fails ~/ 5).clamp(1, 8);
    final seconds = 30 * (1 << (step - 1));
    return Duration(seconds: seconds > 3600 ? 3600 : seconds);
  }

  void _clearLockState() {
    final prefs = ref.read(prefsStoreProvider);
    _fails = 0;
    _lockedUntil = null;
    prefs.remove(_kFails);
    prefs.remove(_kLockUntil);
    prefs.remove(_kLockElapsed);
    prefs.remove(_kLockBoot);
  }

  Future<String?> _sign(String b64) => ref.read(nativeChannelProvider).ksSign(b64);

  /// PIN Keystore'ga bog'langan, lekin kalit yo'q (yangi telefon / zaxiradan tiklash):
  /// eski PIN ishlamaydi, yangisini o'rnatish so'raladi. Keystore xatosida (`null`) hech narsa o'zgarmaydi.
  Future<void> _checkKeystoreLoss() async {
    if (widget.setupMode) return;
    final stored = widget.expectedPin ?? ref.read(prefsStoreProvider).getString('tracker-auth') ?? '';
    if (!PinHash.isBound(stored)) return;
    final has = await ref.read(nativeChannelProvider).ksHas();
    if (has == false && mounted) {
      setState(() {
        _recovery = true;
        _firstPin = '';
        _pin = '';
      });
    }
  }

  Future<void> _checkBio() async {
    final avail = await ref.read(nativeChannelProvider).bioAvail();
    if (mounted) {
      setState(() => _bioAvail = avail);
      if (avail && !widget.setupMode) {
        ref.read(nativeChannelProvider).bioAuth();
      }
    }
  }

  Future<void> _confirmOwner() async {
    final res = await ref.read(nativeChannelProvider).devAuth();
    if (!mounted) return;
    setState(() {
      _ownerOk = res == 'ok';
      _ownerError = switch (res) {
        'ok' => null,
        'no_lock' => 'Avval telefon sozlamalarida ekran qulfini o’rnating.',
        _ => 'Tasdiqlanmadi. Qayta urining.',
      };
    });
  }

  Future<void> _tapDigit(String d) async {
    if (_busy || (_recovery && !_ownerOk)) return;
    if (!_recovery && _lockedUntil != null && DateTime.now().isBefore(_lockedUntil!)) {
      return;
    }
    if (_pin.length >= 4) return;
    setState(() {
      _error = false;
      _pin += d;
    });
    if (_pin.length != 4) return;

    final prefs = ref.read(prefsStoreProvider);
    if (widget.setupMode || _recovery) {
      if (_firstPin.isEmpty) {
        setState(() {
          _firstPin = _pin;
          _pin = '';
        });
      } else if (_firstPin == _pin) {
        if (_recovery && widget.onPinSet == null) {
          _busy = true;
          try {
            await prefs.setString('tracker-auth', await PinHash.create(_pin, _sign));
          } finally {
            _busy = false;
          }
          _clearLockState();
          if (!mounted) return;
          setState(() => _recovery = false);
        } else {
          widget.onPinSet?.call(_pin);
        }
        ref.read(navProvider.notifier).setUnlocked(true);
      } else {
        setState(() {
          _error = true;
          _firstPin = '';
          _pin = '';
        });
      }
      return;
    }

    _busy = true;
    var ok = false;
    try {
      final saved = widget.expectedPin ?? prefs.getString('tracker-auth') ?? '';
      ok = saved.isEmpty || await PinHash.check(_pin, saved, _sign);
      if (ok && saved.isNotEmpty && !PinHash.isBound(saved)) {
        // Eski (ochiq yoki v2) PIN birinchi muvaffaqiyatli kirishda Keystore'ga bog'langan xeshga almashtiriladi.
        final upgraded = await PinHash.create(_pin, _sign);
        if (PinHash.isBound(upgraded) || !PinHash.isHashed(saved)) {
          await prefs.setString('tracker-auth', upgraded);
        }
      }
    } finally {
      _busy = false;
    }
    if (!mounted) return;
    if (ok) {
      _clearLockState();
      final verified = widget.onVerified;
      if (verified != null) {
        verified();
      } else {
        ref.read(navProvider.notifier).setUnlocked(true);
      }
    } else {
      _fails++;
      prefs.setString(_kFails, '$_fails');
      setState(() {
        _error = true;
        _pin = '';
        if (_fails % 5 == 0) {
          final delay = _lockDelay(_fails);
          final until = DateTime.now().add(delay);
          _lockedUntil = until;
          prefs.setString(_kLockUntil, '${until.millisecondsSinceEpoch}');
          _saveElapsedLock(delay);
          SemanticsService.announce('PIN vaqtincha bloklandi', TextDirection.ltr);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isLockedOut = !_recovery && _lockedUntil != null && DateTime.now().isBefore(_lockedUntil!);
    final setup = widget.setupMode || _recovery;
    final title = setup
        ? (_firstPin.isEmpty ? StringsUz.pinSetupTitle : 'PINni tasdiqlang')
        : StringsUz.pinUnlockTitle;
    final prompt = isLockedOut
        ? 'Ko’p xato urinish. Birozdan keyin qayta urining.'
        : (_recovery && _firstPin.isEmpty
            ? 'Bu qurilmada eski PIN ishlamaydi. Yangi PIN o’rnating.'
            : (setup ? StringsUz.pinSetupPrompt : StringsUz.pinUnlockPrompt));
    final needOwner = _recovery && !_ownerOk;
    final shown = needOwner
        ? (_ownerError ?? 'Eski PIN ishlamaydi. Davom etish uchun telefon qulfini tasdiqlang.')
        : prompt;

    return Scaffold(
      backgroundColor: t.bg,
      body: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title, style: TextStyle(color: t.tx, fontSize: 24, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                shown,
                textAlign: TextAlign.center,
                style: TextStyle(color: (_error || isLockedOut) ? t.lockErr : t.mu, fontSize: 13.5),
              ),
            ),
            if (needOwner)
              TextButton(onPressed: _confirmOwner, child: const Text('Telefon qulfi bilan tasdiqlash')),
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(4, (i) {
                final filled = i < _pin.length;
                return Container(
                  width: 16,
                  height: 16,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? t.ac : Colors.transparent,
                    border: Border.all(color: _error ? t.lockErr : t.ac, width: 2),
                  ),
                );
              }),
            ),
            const SizedBox(height: 36),
            for (final row in [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: row.map((d) => _PinKey(label: d, onTap: () => _tapDigit(d))).toList(),
                ),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (!widget.setupMode && _bioAvail)
                  _PinKey(
                    icon: Icons.fingerprint_rounded,
                    onTap: () => ref.read(nativeChannelProvider).bioAuth(),
                  )
                else
                  const SizedBox(width: 92),
                _PinKey(label: '0', onTap: () => _tapDigit('0')),
                _PinKey(
                  icon: Icons.backspace_outlined,
                  onTap: () {
                    if (!_busy && _pin.isNotEmpty) {
                      setState(() => _pin = _pin.substring(0, _pin.length - 1));
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PinKey extends StatelessWidget {
  final String? label;
  final IconData? icon;
  final VoidCallback onTap;
  const _PinKey({this.label, this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Material(
        color: t.lockKey,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 68,
            height: 68,
            child: Center(
              child: icon != null
                  ? Icon(icon, color: t.tx, size: 26)
                  : Text(
                      label!,
                      style: TextStyle(color: t.tx, fontSize: 24, fontWeight: FontWeight.w700),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
