import '../../core/security/pin_hash.dart';
import 'dart:async';
import 'package:flutter/material.dart';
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

  const PinLockScreen({
    super.key,
    this.setupMode = false,
    this.expectedPin,
    this.onPinSet,
  });

  @override
  ConsumerState<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends ConsumerState<PinLockScreen> {

  String _pin = '';
  String _firstPin = '';
  bool _error = false;
  bool _bioAvail = false;
  int _attempts = 0;
  DateTime? _lockedUntil;
  StreamSubscription? _bioSub;

  @override
  void initState() {
    super.initState();
    _checkBio();
    _bioSub = nativeEvents.listen((raw) {
      if (raw is Map && raw['type'] == 'lkBio' && raw['ok'] == true) {
        ref.read(navProvider.notifier).setUnlocked(true);
      }
    });
  }

  @override
  void dispose() {
    _bioSub?.cancel();
    super.dispose();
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

  void _tapDigit(String d) {
    if (_lockedUntil != null && DateTime.now().isBefore(_lockedUntil!)) {
      return;
    }
    if (_pin.length >= 4) return;
    setState(() {
      _error = false;
      _pin += d;
    });
    if (_pin.length == 4) {
      if (widget.setupMode) {
        if (_firstPin.isEmpty) {
          setState(() {
            _firstPin = _pin;
            _pin = '';
          });
        } else if (_firstPin == _pin) {
          widget.onPinSet?.call(_pin);
          ref.read(navProvider.notifier).setUnlocked(true);
        } else {
          setState(() {
            _error = true;
            _firstPin = '';
            _pin = '';
          });
        }
      } else {
        final savedPin = widget.expectedPin ?? ref.read(prefsStoreProvider).getString('tracker-auth');
        if (savedPin == null || savedPin.isEmpty || PinHash.verify(_pin, savedPin)) {
          if (savedPin != null && savedPin.isNotEmpty && !PinHash.isHashed(savedPin)) {
            // Eski ochiq PIN birinchi muvaffaqiyatli kirishda xeshga almashtiriladi.
            ref.read(prefsStoreProvider).setString('tracker-auth', PinHash.hash(_pin));
          }
          _attempts = 0;
          ref.read(navProvider.notifier).setUnlocked(true);
        } else {
          _attempts++;
          setState(() {
            _error = true;
            _pin = '';
            if (_attempts >= 5) {
              _lockedUntil = DateTime.now().add(const Duration(seconds: 30));
              _attempts = 0;
            }
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isLockedOut = _lockedUntil != null && DateTime.now().isBefore(_lockedUntil!);
    final title = widget.setupMode
        ? (_firstPin.isEmpty ? StringsUz.pinSetupTitle : 'PINni tasdiqlang')
        : StringsUz.pinUnlockTitle;
    final prompt = isLockedOut
        ? 'Ko’p xato urinish. 30 soniya kuting.'
        : (widget.setupMode ? StringsUz.pinSetupPrompt : StringsUz.pinUnlockPrompt);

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
                prompt,
                textAlign: TextAlign.center,
                style: TextStyle(color: (_error || isLockedOut) ? t.lockErr : t.mu, fontSize: 13.5),
              ),
            ),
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
                    if (_pin.isNotEmpty) {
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
