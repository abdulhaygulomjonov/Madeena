import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/app_strings.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/cloud/drive_sync.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/storage/unified_store.dart';
import '../../core/widgets/modal_sheet.dart';
import '../assistive/assist_store.dart';
import '../notifications/notif_settings_screen.dart';
import '../onboarding/pin_lock_screen.dart';
import 'profile_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  String _themeLabel(String theme) => switch (theme) {
        'light' => StringsUz.prefThemeLight,
        'dark' => StringsUz.prefThemeDark,
        _ => StringsUz.prefThemeAuto,
      };

  Future<void> _toggleAssist(BuildContext context, WidgetRef ref, bool on) async {
    final native = ref.read(nativeChannelProvider);
    await ref.read(assistProvider.notifier).setOn(on);
    if (!on || await native.a11yOn() || !context.mounted) return;
    final open = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yordamchi tugma'),
        content: const Text(
          'Tugma boshqa ilovalar ustida ham chiqishi uchun Maxsus imkoniyatlarda '
          '"Madeena bloklash" xizmatini yoqing. Aks holda u faqat shu ilova ichida ko’rinadi.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Keyinroq')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Sozlamalarni ochish')),
        ],
      ),
    );
    if (open == true) await native.blkOpenA11y();
  }

  Future<void> _showConflictDialog(BuildContext context, WidgetRef ref, DriveConflictInfo conflict) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ma’lumotlar farq qiladi'),
        content: Text(
          'Telefondagi va Google’dagi nusxa (${conflict.remoteModified}) ikkalasi ham o’zgargan. Qaysi biri saqlansin?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Keyinroq')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'local'),
            child: const Text('Shu qurilmadagi'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'remote'),
            child: const Text('Google’dagini olish'),
          ),
        ],
      ),
    );
    if (choice == 'local') {
      await ref.read(driveSyncProvider.notifier).resolveKeepLocal();
    } else if (choice == 'remote') {
      await ref.read(driveSyncProvider.notifier).resolveKeepRemote();
    }
  }

  Future<void> _managePin(BuildContext context, WidgetRef ref, bool hasPin) async {
    final prefs = ref.read(prefsStoreProvider);
    final store = ref.read(unifiedStoreProvider);
    if (hasPin) {
      final act = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('PIN qulf'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Bekor')),
            TextButton(onPressed: () => Navigator.pop(ctx, 'off'), child: const Text('O’chirish')),
            FilledButton(onPressed: () => Navigator.pop(ctx, 'change'), child: const Text('O’zgartirish')),
          ],
        ),
      );
      if (act == 'off') {
        await prefs.remove('tracker-auth');
        await store.setLs('tracker-auth', null);
        return;
      }
      if (act != 'change' || !context.mounted) return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => PinLockScreen(
          setupMode: true,
          onPinSet: (pin) async {
            await prefs.setString('tracker-auth', pin);
            await store.setLs('tracker-auth', pin);
            if (ctx.mounted) Navigator.of(ctx).pop();
          },
        ),
      ),
    );
  }

  Widget _guestCard(BuildContext context, WidgetRef ref, AppTokens t, DriveSyncState drive) {
    return Column(
      children: [
        Icon(Icons.phone_android_rounded, color: t.ac, size: 34),
        const SizedBox(height: 8),
        Text('Guest', style: TextStyle(color: t.tx, fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(
          drive.status.isNotEmpty
              ? drive.status
              : 'Ma’lumotlar faqat shu telefonda saqlanadi. Ilova o’chirilsa, ular yo’qoladi va tiklanmaydi.',
          textAlign: TextAlign.center,
          style: TextStyle(color: t.mu, fontSize: 13.5, height: 1.4),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFC5824E),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: drive.busy ? null : () => ref.read(driveSyncProvider.notifier).signIn(),
            icon: const Icon(Icons.login_rounded, size: 19),
            label: const Text('Google bilan kirish', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
          ),
        ),
      ],
    );
  }

  Widget _linkedCard(BuildContext context, WidgetRef ref, AppTokens t, DriveSyncState drive, UserPrefs prefs) {
    final notifier = ref.read(driveSyncProvider.notifier);
    final name = drive.displayName;
    return Column(
      children: [
        Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: t.wsel, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Text(
                name.isEmpty ? 'G' : name.characters.first.toUpperCase(),
                style: TextStyle(color: t.ac, fontSize: 20, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Google akkaunt', style: TextStyle(color: t.mu, fontSize: 12)),
                  const SizedBox(height: 2),
                  Text(
                    drive.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: t.tx, fontSize: 15.5, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (drive.status.isNotEmpty) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(drive.status, style: TextStyle(color: t.mu, fontSize: 12.5)),
          ),
        ],
        if (drive.conflict != null) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _showConflictDialog(context, ref, drive.conflict!),
            icon: Icon(Icons.warning_amber_rounded, color: t.rd),
            label: const Text('Ziddiyatni hal qilish'),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: drive.busy
                    ? null
                    : () async {
                        try {
                          await notifier.switchAccount();
                        } catch (_) {}
                      },
                icon: const Icon(Icons.swap_horiz_rounded, size: 19),
                label: const Text('Almashtirish', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: t.rd,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: drive.busy ? null : () => _confirmSignOut(context, ref),
                icon: const Icon(Icons.logout_rounded, size: 19),
                label: const Text('Chiqish', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFC5824E),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: drive.busy ? null : () => notifier.syncNow(interactive: true),
            child: const Text('Sinxronlash', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
          ),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Avto sinxron (4 soniya)', style: TextStyle(color: t.tx, fontSize: 14)),
          value: prefs.gsync,
          onChanged: (v) => ref.read(prefsProvider.notifier).setGsync(v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Drive’ga yozishga ruxsat', style: TextStyle(color: t.tx, fontSize: 14)),
          subtitle: Text(
            drive.writeEnabled
                ? 'Yoqilgan (yozishdan oldin zaxira olinadi)'
                : 'O’chiq — xavfsizlik uchun faqat o’qish rejimi',
            style: TextStyle(color: t.mu, fontSize: 12),
          ),
          value: drive.writeEnabled,
          onChanged: (v) => notifier.setWriteEnabled(v),
        ),
      ],
    );
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Akkauntdan chiqish'),
        content: const Text(
          'Ma’lumot Google’da qoladi, lekin sinxron to’xtaydi. Telefondagi ma’lumot Guest rejimida saqlanib qoladi.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Bekor')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Chiqish')),
        ],
      ),
    );
    if (ok == true) await ref.read(driveSyncProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final prefs = ref.watch(prefsProvider);
    final prefsStore = ref.watch(prefsStoreProvider);
    final drive = ref.watch(driveSyncProvider);
    final assistOn = ref.watch(assistProvider.select((s) => s.on));
    final lang = ref.watch(langProvider);
    final str = ref.watch(stringsProvider);
    final hasPin = (prefsStore.getString('tracker-auth') ?? '').isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        _ProfileTile(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ProfileScreen()),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: t.bd),
            boxShadow: t.cardShadow,
          ),
          child: drive.linked
              ? _linkedCard(context, ref, t, drive, prefs)
              : _guestCard(context, ref, t, drive),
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
                title: str.language,
                value: AppStrings.supported[lang] ?? 'O’zbekcha',
                onTap: () {
                  showAppModal(
                    context: context,
                    title: str.language,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: AppStrings.supported.entries
                          .map(
                            (e) => ListTile(
                              title: Text(e.value, style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                              trailing: lang == e.key ? Icon(Icons.check, color: t.ac) : null,
                              onTap: () async {
                                await ref.read(langProvider.notifier).setLang(e.key);
                                await ref.read(unifiedStoreProvider).setLs('tracker-lang', e.key);
                                if (context.mounted) Navigator.of(context).pop();
                              },
                            ),
                          )
                          .toList(),
                    ),
                  );
                },
              ),
              _PrefRow(
                icon: Icons.lock_outline_rounded,
                title: str.pinLock,
                value: hasPin ? 'Yoqilgan' : 'O’chiq',
                onTap: () => _managePin(context, ref, hasPin),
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
                icon: Icons.radio_button_checked_rounded,
                title: 'Yordamchi tugma',
                value: assistOn ? 'Yoqilgan' : 'O’chiq',
                onTap: () => _toggleAssist(context, ref, !assistOn),
              ),
            ],
          ),
        ),
      ],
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

class _ProfileTile extends ConsumerWidget {
  final VoidCallback onTap;
  const _ProfileTile({required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final profile = ref.watch(profileProvider);
    final drive = ref.watch(driveSyncProvider);
    final shown = displayNameFor(profile, drive);
    final letter = shown == 'Guest' ? '' : shown.characters.first.toUpperCase();
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: t.card,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: t.bd),
          boxShadow: t.cardShadow,
        ),
        child: Row(
          children: [
            ProfileAvatar(path: profile.avatarPath, fallbackLetter: letter, size: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Profil', style: TextStyle(color: t.mu, fontSize: 12)),
                  const SizedBox(height: 2),
                  Text(
                    shown,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: t.tx, fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    drive.linked ? drive.email : 'Google ulanmagan',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: t.mu, fontSize: 12.5),
                  ),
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
