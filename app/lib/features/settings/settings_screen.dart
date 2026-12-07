import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/router.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/widgets/modal_sheet.dart';
import '../notifications/notif_settings_screen.dart';
import 'blocker_settings_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  String _themeLabel(String theme) => switch (theme) {
        'light' => StringsUz.prefThemeLight,
        'dark' => StringsUz.prefThemeDark,
        _ => StringsUz.prefThemeAuto,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final prefs = ref.watch(prefsProvider);
    final prefsStore = ref.watch(prefsStoreProvider);
    final native = ref.read(nativeChannelProvider);
    final email = prefsStore.getString(PrefsKeys.gEmail) ?? '';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: t.bd),
            boxShadow: t.cardShadow,
          ),
          child: Column(
            children: [
              Text(
                email.isEmpty ? StringsUz.signInTitle : email,
                style: TextStyle(
                  color: t.tx,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                StringsUz.signInDesc,
                textAlign: TextAlign.center,
                style: TextStyle(color: t.mu, fontSize: 13.5, height: 1.4),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFC5824E),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                  onPressed: () => native.gPick(),
                  child: Text(
                    email.isEmpty ? StringsUz.signInBtn : 'Akkauntni almashtirish',
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _CardTile(
          title: StringsUz.restoreTitle,
          subtitle: StringsUz.restoreDesc,
          onTap: () => ref.read(navProvider.notifier).openApp(MiniApp.exportData),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: t.bd),
            boxShadow: t.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
                child: Text(
                  StringsUz.prefsHeader,
                  style: TextStyle(color: t.mu, fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
              _PrefRow(
                icon: Icons.nightlight_round_outlined,
                title: StringsUz.prefTheme,
                value: _themeLabel(prefs.theme),
                onTap: () {
                  showAppModal(
                    context: context,
                    title: StringsUz.prefTheme,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ('light', StringsUz.prefThemeLight),
                        ('dark', StringsUz.prefThemeDark),
                        ('auto', StringsUz.prefThemeAuto),
                      ]
                          .map(
                            (opt) => ListTile(
                              title: Text(opt.$2, style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                              trailing: prefs.theme == opt.$1 ? Icon(Icons.check, color: t.ac) : null,
                              onTap: () {
                                ref.read(prefsProvider.notifier).setTheme(opt.$1);
                                Navigator.of(context).pop();
                              },
                            ),
                          )
                          .toList(),
                    ),
                  );
                },
              ),
              _PrefRow(
                icon: Icons.language_rounded,
                title: StringsUz.prefLang,
                value: StringsUz.prefLangUz,
                onTap: () => showAppToast(context, 'Til: O’zbekcha'),
              ),
              _PrefRow(
                icon: Icons.notifications_outlined,
                title: 'Bildirishnomalar',
                value: 'Sozlash',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const NotifSettingsScreen()),
                ),
              ),
              _PrefRow(
                icon: Icons.shield_outlined,
                title: 'Himoya va cheklovlar (Alloh bor)',
                value: 'Sozlash',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BlockerSettingsScreen()),
                ),
              ),
              _PrefRow(
                icon: Icons.home_outlined,
                title: 'Bosh ekran rejimi (Launcher)',
                value: 'Ochish',
                onTap: () => ref.read(navProvider.notifier).openApp(MiniApp.launcher),
              ),
              _PrefRow(
                icon: Icons.download_outlined,
                title: StringsUz.titleExport,
                value: 'HTML / JSON',
                onTap: () => ref.read(navProvider.notifier).openApp(MiniApp.exportData),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CardTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _CardTile({required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: t.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: t.bd),
          boxShadow: t.cardShadow,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(color: t.tx, fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: t.mu, fontSize: 13)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: t.mu),
          ],
        ),
      ),
    );
  }
}

class _PrefRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final VoidCallback onTap;

  const _PrefRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: t.ac),
      title: Text(title, style: TextStyle(color: t.tx, fontSize: 15.5, fontWeight: FontWeight.w700)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: TextStyle(color: t.mu, fontSize: 13.5)),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right_rounded, color: t.mu, size: 20),
        ],
      ),
    );
  }
}
