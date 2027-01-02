import '../../core/app_log.dart';
import '../../core/user_error.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/cloud/account_sync.dart';
import '../../core/widgets/modal_sheet.dart';
import '../focus/focus_store.dart';
import 'promo_service.dart';
import '../../app/l10n/strings_ui.dart';

const _kPromoEmpty = 'Kodni kiriting';
const _kPromoChecking = 'Tekshirilmoqda…';

Future<void> showPromoDialog(BuildContext context, WidgetRef ref) {
  final codeCtrl = TextEditingController();
  final promo = ref.read(promoServiceProvider);
  final driveState = ref.read(accountSyncProvider);
  String? statusMsg;
  bool statusOk = false;
  bool busy = false;
  bool restoredOnce = false;

  if (driveState.linked && !restoredOnce) {
    restoredOnce = true;
    promo.restoreRedemptions().then((n) {
      if (n > 0) ref.invalidate(focusProvider);
    }).catchError((Object e, StackTrace st) { AppLog.error(e, st, 'promo.restore'); });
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
                          statusMsg = _kPromoEmpty;
                          statusOk = false;
                        });
                        return;
                      }
                      setS(() {
                        busy = true;
                        statusMsg = _kPromoChecking;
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
                          statusMsg = userError(e);
                          statusOk = false;
                        });
                      }
                    },
              child: const Text(UiStr.sFaollashtirish),
            ),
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
