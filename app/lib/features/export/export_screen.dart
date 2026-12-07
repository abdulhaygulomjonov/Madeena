import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/migration_service.dart';
import '../../core/widgets/modal_sheet.dart';

class ExportScreen extends ConsumerWidget {
  const ExportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final mig = ref.read(migrationServiceProvider);
    final native = ref.read(nativeChannelProvider);
    final importCtrl = TextEditingController();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: t.bd),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Eksport',
                style: TextStyle(color: t.tx, fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'Barcha ma’lumotlarni JSON ko’rinishida saqlang yoki boshqa qurilmaga o’tkazing.',
                style: TextStyle(color: t.mu, fontSize: 13.5),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: t.ac, foregroundColor: t.onAc),
                onPressed: () async {
                  final json = await mig.exportSnapshotJson();
                  await native.saveDocBackup(json);
                  await Clipboard.setData(ClipboardData(text: json));
                  if (context.mounted) {
                    showAppToast(context, 'Nusxa saqlandi va buferga olindi');
                  }
                },
                icon: const Icon(Icons.download_rounded),
                label: const Text('JSON eksport'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: t.bd),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Ma’lumotlarni tiklash',
                style: TextStyle(color: t.tx, fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: importCtrl,
                maxLines: 4,
                style: TextStyle(color: t.tx, fontSize: 12.5),
                decoration: InputDecoration(
                  hintText: 'JSON zaxira nusxasini shu yerga qo’ying…',
                  hintStyle: TextStyle(color: t.mu),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final raw = importCtrl.text.trim();
                  if (raw.isEmpty) return;
                  try {
                    final count = await mig.importSnapshotJson(raw);
                    if (context.mounted) {
                      showAppToast(context, '$count ta yozuv tiklandi');
                    }
                  } catch (_) {
                    if (context.mounted) {
                      showAppToast(context, 'JSON formati noto’g’ri');
                    }
                  }
                },
                icon: Icon(Icons.restore_rounded, color: t.ac),
                label: Text('Tiklash', style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
