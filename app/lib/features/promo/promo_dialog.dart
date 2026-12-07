import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/widgets/modal_sheet.dart';
import 'promo_service.dart';

Future<void> showPromoDialog(BuildContext context, WidgetRef ref) {
  final codeCtrl = TextEditingController();
  final promo = ref.read(promoServiceProvider);
  String? statusMsg;
  bool statusOk = false;
  bool busy = false;

  return showAppModal(
    context: context,
    title: 'Promo kod',
    isSheet: false,
    child: StatefulBuilder(
      builder: (ctx, setS) {
        final t = context.tokens;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Kodni kiriting va mukofotni oling.',
              style: TextStyle(color: t.mu, fontSize: 13.5),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: codeCtrl,
              textCapitalization: TextCapitalization.characters,
              textAlign: TextAlign.center,
              style: TextStyle(color: t.tx, fontWeight: FontWeight.w800, letterSpacing: 1.5),
              decoration: InputDecoration(
                hintText: 'KOD',
                hintStyle: TextStyle(color: t.mu),
                filled: true,
                fillColor: t.bg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            if (statusMsg != null) ...[
              const SizedBox(height: 8),
              Text(
                statusMsg!,
                style: TextStyle(color: statusOk ? t.ac : t.rd, fontSize: 13),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: t.ac, foregroundColor: t.onAc),
              onPressed: busy
                  ? null
                  : () async {
                      final raw = codeCtrl.text.trim();
                      if (raw.isEmpty) {
                        setS(() {
                          statusMsg = 'Kodni kiriting';
                          statusOk = false;
                        });
                        return;
                      }
                      setS(() {
                        busy = true;
                        statusMsg = 'Tekshirilmoqda…';
                        statusOk = true;
                      });
                      try {
                        final rw = await promo.redeem(raw);
                        setS(() {
                          busy = false;
                          statusMsg = 'Tabriklaymiz! ${rw.describe()}';
                          statusOk = true;
                          codeCtrl.clear();
                        });
                      } catch (e) {
                        setS(() {
                          busy = false;
                          statusMsg = e.toString().replaceFirst('Exception: ', '');
                          statusOk = false;
                        });
                      }
                    },
              child: const Text('Faollashtirish'),
            ),
            if (promo.isAdminLocal) ...[
              const SizedBox(height: 6),
              OutlinedButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _showPromoAdminModal(context, ref);
                },
                child: const Text('Admin: kodlarni boshqarish'),
              ),
            ],
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text(StringsUz.close),
            ),
          ],
        );
      },
    ),
  );
}

void _showPromoAdminModal(BuildContext context, WidgetRef ref) {
  final promo = ref.read(promoServiceProvider);
  showAppModal(
    context: context,
    title: 'Promo kodlar',
    child: FutureBuilder<List<PromoDoc>>(
      future: promo.listPromos(),
      builder: (ctx, snap) {
        final t = context.tokens;
        if (snap.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.hasError) {
          return Text(snap.error.toString(), style: TextStyle(color: t.rd));
        }
        final rows = snap.data ?? [];
        return SizedBox(
          height: 360,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: t.ac, foregroundColor: t.onAc),
                onPressed: () => _showPromoEditor(ctx, ref, null),
                child: const Text('+ Yangi kod'),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: rows.isEmpty
                    ? Center(child: Text('Hali kod yo’q.', style: TextStyle(color: t.mu)))
                    : ListView.builder(
                        itemCount: rows.length,
                        itemBuilder: (_, i) {
                          final p = rows[i];
                          return ListTile(
                            title: Text(p.id, style: TextStyle(color: t.tx, fontWeight: FontWeight.w800)),
                            subtitle: Text(
                              '${p.active ? 'faol' : 'o’chiq'} · ${p.uses}${p.maxUses != null ? ' / ${p.maxUses}' : ' marta'} · ${p.reward.describe()}',
                              style: TextStyle(color: t.mu, fontSize: 12),
                            ),
                            trailing: IconButton(
                              icon: Icon(Icons.delete_outline, color: t.rd),
                              onPressed: () async {
                                await promo.deletePromo(p.id);
                                if (ctx.mounted) Navigator.of(ctx).pop();
                              },
                            ),
                            onTap: () => _showPromoEditor(ctx, ref, p),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

void _showPromoEditor(BuildContext context, WidgetRef ref, PromoDoc? existing) {
  final codeCtrl = TextEditingController(text: existing?.id ?? '');
  final starsCtrl = TextEditingController(text: '${existing?.reward.stars ?? 10}');
  final limitCtrl = TextEditingController(text: existing?.maxUses?.toString() ?? '');
  final emailCtrl = TextEditingController(text: existing?.onlyEmail ?? '');
  bool active = existing?.active ?? true;

  showAppModal(
    context: context,
    title: existing == null ? 'Yangi promo kod' : existing.id,
    child: StatefulBuilder(
      builder: (ctx, setS) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: codeCtrl,
              enabled: existing == null,
              decoration: const InputDecoration(labelText: 'Kod'),
            ),
            TextField(
              controller: starsCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Yulduz miqdori'),
            ),
            TextField(
              controller: limitCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Limit (ixtiyoriy)'),
            ),
            TextField(
              controller: emailCtrl,
              decoration: const InputDecoration(labelText: 'Shaxsiy email (ixtiyoriy)'),
            ),
            SwitchListTile(
              title: const Text('Faol'),
              value: active,
              onChanged: (v) => setS(() => active = v),
            ),
            FilledButton(
              onPressed: () async {
                await ref.read(promoServiceProvider).savePromo(
                      code: codeCtrl.text,
                      stars: int.tryParse(starsCtrl.text) ?? 0,
                      items: existing?.reward.items ?? const [],
                      active: active,
                      maxUses: int.tryParse(limitCtrl.text),
                      onlyEmail: emailCtrl.text.trim(),
                    );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text(StringsUz.save),
            ),
          ],
        );
      },
    ),
  );
}
