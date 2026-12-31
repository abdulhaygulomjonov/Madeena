import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/router.dart';
import 'pin_lock_screen.dart';

/// PIN qulfi butun `Navigator` ustida turadi (`MaterialApp.builder`): ochiq qolgan
/// sahifa, dialog va pastki oynalar ham yopiladi. Ostidagi holat (masalan,
/// to'ldirilayotgan forma) saqlanadi, lekin ko'rinmaydi va bosilmaydi.
class LockGate extends ConsumerWidget {
  final Widget child;
  const LockGate({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locked = ref.watch(navProvider.select((n) => !n.unlocked));
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: locked,
          child: Offstage(offstage: locked, child: child),
        ),
        // Alohida ScaffoldMessenger: ostidagi snackbar qulf ekraniga chiqmaydi.
        if (locked) const ScaffoldMessenger(child: PinLockScreen()),
      ],
    );
  }
}
