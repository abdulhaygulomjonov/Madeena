import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_tokens.dart';
import 'cloud_sync_service.dart';
import 'sync_models.dart';

/// Yuqori qismdagi ixcham sinxron belgisi. Faqat xato bo'lganda ko'rinadi:
/// aks holda ma'lumot bulutga bormayotganini foydalanuvchi bilmay qoladi.
class SyncStatusPill extends ConsumerWidget {
  final VoidCallback? onTap;
  const SyncStatusPill({super.key, this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(cloudSyncProvider);
    final label = sync.label;
    if (!sync.linked || label.isEmpty || sync.phase != SyncPhase.error) {
      return const SizedBox.shrink();
    }

    final t = context.tokens;
    final (IconData icon, Color color) = switch (sync.phase) {
      SyncPhase.synced => (Icons.cloud_done_outlined, t.ac),
      SyncPhase.offline => (Icons.cloud_off_outlined, t.mu),
      SyncPhase.syncing => (Icons.cloud_upload_outlined, t.ac),
      SyncPhase.error => (Icons.error_outline_rounded, t.rd),
      SyncPhase.guest => (Icons.phone_android_rounded, t.mu),
    };

    return Semantics(
      label: label,
      button: sync.phase == SyncPhase.error,
      child: InkWell(
        onTap: onTap ??
            (sync.phase == SyncPhase.error
                ? () => ref.read(cloudSyncProvider.notifier).syncAll(interactive: true)
                : null),
        borderRadius: BorderRadius.circular(99),
        child: Container(
          margin: const EdgeInsets.only(bottom: 4),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
