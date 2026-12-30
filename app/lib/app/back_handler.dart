import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/native_bridge/native_channel.dart';
import '../features/focus/focus_store.dart';
import 'l10n/strings_uz.dart';
import 'router.dart';

/// Implements the exact `window.nativeBack` / `handleBack()` contract from `index.html`:
/// 1. Pop top-most overlay if any.
/// 2. Close drawer if open.
/// 3. If inside a mini-app (or open table), step back one level (`backApp`).
/// 4. If on a non-home tab, switch to `MainTab.home`.
/// 5. Only on `MainTab.home` with no overlays: prompt "Ilovadan chiqilsinmi?".
class AppBackHandler extends ConsumerWidget {
  final Widget child;
  const AppBackHandler({super.key, required this.child});

  Future<bool> _handleStep(BuildContext context, WidgetRef ref) async {
    final nav = ref.read(navProvider);
    final notifier = ref.read(navProvider.notifier);

    if (!nav.unlocked) {
      // Lock screen blocks back navigation.
      return false;
    }
    if (notifier.popOverlay()) {
      return false;
    }
    if (nav.drawerOpen) {
      notifier.setDrawer(false);
      return false;
    }
    if (nav.inMiniApp) {
      notifier.backApp();
      return false;
    }
    if (nav.tab == MainTab.focus && ref.read(focusProvider).back()) {
      return false;
    }
    if (nav.tab != MainTab.home) {
      notifier.showTab(MainTab.home);
      return false;
    }

    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(StringsUz.exitPrompt),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(StringsUz.exitNo),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(StringsUz.exitYes),
          ),
        ],
      ),
    );

    if (shouldExit == true) {
      await ref.read(nativeChannelProvider).exitApp();
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _handleStep(context, ref);
      },
      child: child,
    );
  }
}
