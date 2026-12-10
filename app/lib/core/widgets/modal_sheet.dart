import 'package:flutter/material.dart';
import '../../app/theme/app_tokens.dart';

/// Equivalent to `mdl(html, sheet)` / `mclose()` in `block-01.js`.
Future<T?> showAppModal<T>({
  required BuildContext context,
  required String title,
  required Widget child,
  bool isSheet = true,
  // true: child balandligi ekran bilan cheklanadi (ichida o'zi aylantiriladigan oynalar uchun).
  bool flexChild = false,
}) {
  final t = context.tokens;
  if (isSheet) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: t.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            14,
            18,
            18 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: t.bd,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                title,
                style: TextStyle(
                  color: t.tx,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              if (flexChild) Flexible(child: child) else child,
            ],
          ),
        ),
      ),
    );
  }
  return showDialog<T>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: t.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(title, style: TextStyle(color: t.tx, fontWeight: FontWeight.w800)),
      content: child,
    ),
  );
}

void showAppToast(BuildContext context, String message) {
  final t = context.tokens;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message, style: TextStyle(color: t.onAc, fontWeight: FontWeight.w600)),
        backgroundColor: t.ac,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        duration: const Duration(seconds: 2),
      ),
    );
}
