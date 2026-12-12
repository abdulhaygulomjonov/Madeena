import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/cloud/drive_sync.dart';
import '../../core/widgets/modal_sheet.dart';
import '../focus/focus_store.dart';
import 'promo_service.dart';
import '../../app/l10n/strings_ui.dart';

Future<void> showPromoDialog(BuildContext context, WidgetRef ref) {
  final codeCtrl = TextEditingController();
  final promo = ref.read(promoServiceProvider);
  final driveState = ref.read(driveSyncProvider);
  String? statusMsg;
  bool statusOk = false;
  bool busy = false;
  bool restoredOnce = false;

  if (driveState.linked && !restoredOnce) {
    restoredOnce = true;
    promo.restoreRedemptions().then((n) {
      if (n > 0) ref.invalidate(focusProvider);
    }).catchError((_) {});
  }

  return showAppModal<void>(
    context: context,
    title: UiStr.sPromoKod,
    isSheet: false,
    child: StatefulBuilder(
      builder: (ctx, setS) {
        final t = context.tokens;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              UiStr.sKodniKiritingVaMukofotni,
              style: TextStyle(color: t.mu, fontSize: 13.5),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: codeCtrl,
              textCapitalization: TextCapitalization.characters,
              textAlign: TextAlign.center,
              style: TextStyle(color: t.tx, fontWeight: FontWeight.w800, letterSpacing: 1.5),
              decoration: InputDecoration(
                hintText: UiStr.sKod,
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
                        ref.invalidate(focusProvider);
                        if (!ctx.mounted) return;
                        setS(() {
                          busy = false;
                          statusMsg = 'Tabriklaymiz! ${rw.describe()}${rw.msg.isNotEmpty ? ' — ${rw.msg}' : ''}';
                          statusOk = true;
                          codeCtrl.clear();
                        });
                      } catch (e) {
                        if (!ctx.mounted) return;
                        setS(() {
                          busy = false;
                          statusMsg = e.toString().replaceFirst('Exception: ', '');
                          statusOk = false;
                        });
                      }
                    },
              child: const Text(UiStr.sFaollashtirish),
            ),
            if (promo.isAdminLocal) ...[
              const SizedBox(height: 6),
              OutlinedButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _showPromoAdminModal(context, ref);
                },
                child: const Text(UiStr.sAdminKodlarniBoshqarish),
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
  ).whenComplete(codeCtrl.dispose);
}

void _showPromoAdminModal(BuildContext context, WidgetRef ref) {
  final promo = ref.read(promoServiceProvider);
  showAppModal(
    context: context,
    title: UiStr.sPromoKodlar,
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
          height: 380,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: t.ac, foregroundColor: t.onAc),
                onPressed: () => _showPromoEditor(ctx, ref, null),
                child: const Text(UiStr.sYangiKod),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: rows.isEmpty
                    ? Center(child: Text(UiStr.sHaliKodYoq, style: TextStyle(color: t.mu)))
                    : ListView.builder(
                        itemCount: rows.length,
                        itemBuilder: (_, i) {
                          final p = rows[i];
                          final expText = p.expiresAt != null
                              ? ' · ${p.expiresAt!.year}-${p.expiresAt!.month.toString().padLeft(2, '0')}-${p.expiresAt!.day.toString().padLeft(2, '0')}'
                              : '';
                          return ListTile(
                            title: Text(p.id, style: TextStyle(color: t.tx, fontWeight: FontWeight.w800)),
                            subtitle: Text(
                              '${p.active ? 'faol' : 'o’chiq'} · ${p.uses}${p.maxUses != null ? ' / ${p.maxUses}' : ' marta'}$expText · ${p.reward.describe()}',
                              style: TextStyle(color: t.mu, fontSize: 12),
                            ),
                            trailing: IconButton(tooltip: UiStr.sOchirish, 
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
  final isNew = existing == null;
  final codeCtrl = TextEditingController(text: existing?.id ?? '');
  final starsCtrl = TextEditingController(text: '${existing?.reward.stars ?? 0}');
  final msgCtrl = TextEditingController(text: existing?.reward.msg ?? '');
  final limitCtrl = TextEditingController(text: existing?.maxUses?.toString() ?? '');
  final emailCtrl = TextEditingController(text: existing?.onlyEmail ?? '');
  DateTime? expiresAt = existing?.expiresAt;
  bool active = existing?.active ?? true;
  String? errMsg;
  bool saving = false;

  showAppModal(
    context: context,
    title: isNew ? 'Yangi promo kod' : existing.id,
    child: StatefulBuilder(
      builder: (ctx, setS) {
        final t = context.tokens;
        final expLabel = expiresAt == null
            ? 'Cheksiz'
            : '${expiresAt!.year}-${expiresAt!.month.toString().padLeft(2, '0')}-${expiresAt!.day.toString().padLeft(2, '0')}';
        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: codeCtrl,
                enabled: isNew,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: UiStr.sKodAz09),
              ),
              TextField(
                controller: starsCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: UiStr.sYulduzMiqdori),
              ),
              TextField(
                controller: msgCtrl,
                decoration: const InputDecoration(labelText: UiStr.sXabarIxtiyoriy),
              ),
              TextField(
                controller: limitCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: UiStr.sUmumiyLimitBoshCheksiz),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(UiStr.sMuddatBoshCheksiz),
                subtitle: Text(expLabel),
                trailing: expiresAt != null
                    ? IconButton(tooltip: UiStr.sTozalash, 
                        icon: const Icon(Icons.clear),
                        onPressed: () => setS(() => expiresAt = null),
                      )
                    : const Icon(Icons.calendar_today_outlined),
                onTap: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: expiresAt ?? DateTime.now().add(const Duration(days: 7)),
                    firstDate: DateTime(2024),
                    lastDate: DateTime(2040),
                  );
                  if (d != null) {
                    setS(() => expiresAt = DateTime(d.year, d.month, d.day, 23, 59, 59));
                  }
                },
              ),
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: UiStr.sFaqatShuEmailUchun),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(UiStr.sFaol),
                value: active,
                onChanged: (v) => setS(() => active = v),
              ),
              if (!isNew)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('Ishlatilgan: ${existing.uses} marta', style: TextStyle(color: t.mu, fontSize: 13)),
                ),
              if (errMsg != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(errMsg!, style: TextStyle(color: t.rd, fontSize: 13)),
                ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        setS(() {
                          saving = true;
                          errMsg = null;
                        });
                        try {
                          await ref.read(promoServiceProvider).savePromo(
                                code: codeCtrl.text,
                                isNew: isNew,
                                stars: int.tryParse(starsCtrl.text) ?? 0,
                                items: existing?.reward.items ?? const [],
                                active: active,
                                msg: msgCtrl.text,
                                maxUses: int.tryParse(limitCtrl.text.trim()),
                                onlyEmail: emailCtrl.text.trim(),
                                expiresAt: expiresAt,
                              );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        } catch (e) {
                          setS(() {
                            saving = false;
                            errMsg = e.toString().replaceFirst('Exception: ', '');
                          });
                        }
                      },
                child: const Text(StringsUz.save),
              ),
            ],
          ),
        );
      },
    ),
  );
}
