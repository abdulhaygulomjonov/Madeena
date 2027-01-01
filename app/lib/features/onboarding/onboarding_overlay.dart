import '../../core/models/keys.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../../app/l10n/strings_ui.dart';
import '../../core/app_log.dart';
import '../../core/cloud/account_sync.dart';
import '../../core/cloud/sync_data_probe.dart';
import '../settings/switch_account_dialog.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/storage/unified_store.dart';

class _OnbPage {
  final IconData icon;
  final String title;
  final String body;
  const _OnbPage(this.icon, this.title, this.body);
}

const _pages = <_OnbPage>[
  _OnbPage(
    Icons.schedule_outlined,
    'Kun jadvali va Namoz vaqtlari',
    'Kundalik vazifalaringizni namoz vaqtlari atrofida tartiblang, eslatma va vidjetlardan foydalaning.',
  ),
  _OnbPage(
    Icons.menu_book_outlined,
    'Daloil, Zikrlar va Jadvallar',
    'Daloil ul-Xayrot bo‘limlari, zikr hisoblagich va moslashuvchan jadvallar bir joyda.',
  ),
  _OnbPage(
    Icons.park_outlined,
    'Fokus bog‘i va Xavfsiz zaxira',
    'Fokus seanslari bilan bog‘ingizni o‘stiring, ma’lumotlaringizni Google akkaunt yoki faylga zaxiralang.',
  ),
];

/// Faqat yangi foydalanuvchilar uchun 3 bosqichli qisqa tanishtiruv.
/// Mavjud ma'lumoti bor foydalanuvchilarga ko'rinmaydi.
class OnboardingOverlay extends ConsumerStatefulWidget {
  const OnboardingOverlay({super.key});

  @override
  ConsumerState<OnboardingOverlay> createState() => _OnboardingOverlayState();
}

class _OnboardingOverlayState extends ConsumerState<OnboardingOverlay> {
  static const _doneKey = 'g-onb-done';
  bool _show = false;
  int _idx = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  Future<void> _check() async {
    final prefs = ref.read(prefsStoreProvider);
    if (prefs.getString(_doneKey) == '1') return;
    final store = ref.read(unifiedStoreProvider);
    await store.ensureLoaded();
    if (!mounted) return;
    final localPack = <String, dynamic>{
      K.data: store.data,
      K.ls: prefs.exportAllRaw(),
      K.x: {K.prefs: prefs.exportAllRaw()},
    };
    final hasData = SyncDataProbe.hasUserData(localPack) ||
        (prefs.getString('tracker-auth') ?? '').isNotEmpty ||
        (prefs.getString(PrefsKeys.gEmail) ?? '').isNotEmpty;
    if (hasData) {
      unawaited(prefs.setString(_doneKey, '1'));
      return;
    }
    setState(() => _show = true);
  }

  Future<void> _finish() async {
    await ref.read(prefsStoreProvider).setString(_doneKey, '1');
    if (!mounted) return;
    setState(() => _show = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!_show) return const SizedBox.shrink();
    final t = context.tokens;
    final page = _pages[_idx];
    final isLast = _idx == _pages.length - 1;

    return Positioned.fill(
      child: Material(
        color: t.bg,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: TextButton(
                      onPressed: _finish,
                      child: Text(
                        'O‘tkazib yuborish',
                        style: TextStyle(color: t.mu, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 96,
                            height: 96,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: t.ac.withValues(alpha: 0.14),
                              border: Border.all(color: t.ac.withValues(alpha: 0.35)),
                            ),
                            child: Icon(page.icon, size: 44, color: t.ac),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            page.title,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: t.tx, fontWeight: FontWeight.w800, fontSize: 22),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            page.body,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: t.mu, fontSize: 15, height: 1.45),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_pages.length, (i) {
                    final active = i == _idx;
                    return Container(
                      width: active ? 20 : 8,
                      height: 8,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: active ? t.ac : t.bd,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 18),
                if (isLast) ...[
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: t.ac,
                        foregroundColor: t.onAc,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      ),
                      onPressed: () async {
                        try {
                          await ref.read(accountSyncProvider.notifier).signIn(
                                confirmSwitch: (a, b) => confirmAccountSwitch(context, a, b),
                              );
                        } catch (err, stack) {
                          AppLog.error(err, stack, 'onboarding_sign_in');
                        }
                        await _finish();
                      },
                      icon: const Icon(Icons.login_rounded, size: 19),
                      label: const Text(
                        UiStr.sGoogleBilanKirish,
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      ),
                      onPressed: _finish,
                      child: const Text(
                        UiStr.sMehmonDavom,
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                    ),
                  ),
                ] else
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: t.ac,
                        foregroundColor: t.onAc,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      ),
                      onPressed: () => setState(() => _idx++),
                      child: const Text(
                        'Keyingi',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
