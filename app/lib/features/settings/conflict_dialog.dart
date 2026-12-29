import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/l10n/strings_ui.dart';
import '../../core/cloud/drive_sync.dart';

Future<void> showDriveConflictDialog(BuildContext context, WidgetRef ref, DriveConflictInfo conflict) async {
  final summaryText = (conflict.localSummary.isNotEmpty || conflict.remoteSummary.isNotEmpty)
      ? '\n\nTelefondagi: ${conflict.localSummary}\nBulutdagi: ${conflict.remoteSummary}'
      : '';
  final choice = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text(UiStr.sMalumotlarFarqQiladi),
      content: Text(
        conflict.firstLink
            ? 'Ikkala tomonda ham ma’lumot topildi. Qaysi biri saqlansin?$summaryText'
            : conflict.shrinkReason.isEmpty
                ? 'Telefondagi va Google’dagi nusxa (${conflict.remoteModified}) ikkalasi ham o’zgargan. Qaysi biri saqlansin?$summaryText'
                : conflict.incoming
                    ? '${conflict.shrinkReason}\n\nBoshqa qurilmada o’zingiz o’chirgan bo’lsangiz, Google’dagini oling. '
                        'Aks holda shu qurilmadagi nusxani tanlang.$summaryText'
                    : '${conflict.shrinkReason}\n\nO’zingiz o’chirgan bo’lsangiz, shu qurilmadagi nusxani tanlang. '
                        'Aks holda Google’dagini oling.$summaryText',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text(UiStr.sKeyinroq)),
        TextButton(
          onPressed: () => Navigator.pop(ctx, 'local'),
          child: const Text(UiStr.sShuQurilmadagi),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, 'remote'),
          child: const Text(UiStr.sGoogledaginiOlish),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, 'merge'),
          child: const Text(UiStr.sBirlashtirish),
        ),
      ],
    ),
  );
  if (choice == 'merge') {
    await ref.read(driveSyncProvider.notifier).resolveMerge();
  } else if (choice == 'local') {
    await ref.read(driveSyncProvider.notifier).resolveKeepLocal();
  } else if (choice == 'remote') {
    await ref.read(driveSyncProvider.notifier).resolveKeepRemote();
  }
}

/// Ziddiyat paydo bo'lishi bilan oynani istalgan ekranda ko'rsatadi.
class DriveConflictHost extends ConsumerStatefulWidget {
  const DriveConflictHost({super.key});

  @override
  ConsumerState<DriveConflictHost> createState() => _DriveConflictHostState();
}

class _DriveConflictHostState extends ConsumerState<DriveConflictHost> {
  bool _open = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual<DriveConflictInfo?>(
      driveSyncProvider.select((d) => d.conflict),
      (_, next) => _show(next),
      fireImmediately: true,
    );
  }

  void _show(DriveConflictInfo? conflict) {
    if (conflict == null || _open) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _open) return;
      _open = true;
      await showDriveConflictDialog(context, ref, conflict);
      _open = false;
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
