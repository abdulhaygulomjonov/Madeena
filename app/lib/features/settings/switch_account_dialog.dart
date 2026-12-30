import 'package:flutter/material.dart';

import '../../app/l10n/strings_ui.dart';

/// Boshqa akkaunt ulanayotganda rozilik so'raydi.
Future<bool> confirmAccountSwitch(BuildContext context, String previous, String next) async {
  if (!context.mounted) return false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text(UiStr.switchTitle),
      content: Text('${UiStr.switchBody}\n\n$previous → $next'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text(UiStr.sBekor)),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text(UiStr.switchGo)),
      ],
    ),
  );
  return ok ?? false;
}
