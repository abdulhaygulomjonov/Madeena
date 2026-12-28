import '../../core/app_log.dart';
import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/cloud/drive_sync.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/migration_service.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/utils/prayer_times.dart';
import '../notifications/notif_service.dart';
import '../../core/widgets/modal_sheet.dart';
import '../assistive/assist_store.dart';
import '../mini_apps/zikr_volume.dart';
import '../notifications/notif_settings_screen.dart';
import '../onboarding/pin_lock_screen.dart';
import 'profile_screen.dart';
import '../focus/focus_store.dart';
import '../home/home_screen.dart';
import '../promo/promo_service.dart';
import '../../core/security/pin_hash.dart';
import '../../app/l10n/strings_ui.dart';
import '../../core/widgets/madeena_icons.dart';

/// Tanlangan shahar identifikatori: qator qiymati shundan yangilanadi.
final prayerCityProvider = StateProvider<String>((ref) => PrayerLocation.current.id);

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  String _themeLabel(String theme) => switch (theme) {
        'light' => StringsUz.prefThemeLight,
        'dark' => StringsUz.prefThemeDark,
        'system' => 'Tizim bo‘yicha',
        _ => StringsUz.prefThemeAuto,
      };

  Future<void> _toggleAssist(BuildContext context, WidgetRef ref, bool on) async {
    final native = ref.read(nativeChannelProvider);
    await ref.read(assistProvider.notifier).setOn(on);
    if (!on || await native.a11yOn() || !context.mounted) return;
    final open = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(UiStr.sYordamchiTugma),
        content: const Text(
          'Madeena Maxsus imkoniyatlar (AccessibilityService) xizmatidan faqat yordamchi '
          'tugmani boshqa ilovalar ustida ko’rsatish va uning amallarini bajarish uchun foydalanadi. '
          'Xizmat ochiq oyna almashganini sezadi. Ekrandagi matnlar o’qilmaydi, ma’lumot '
          'yig’ilmaydi va hech qayerga yuborilmaydi.\n\n'
          'Rozi bo’lsangiz, sozlamalarda "Madeena yordamchi tugma" xizmatini yoqing.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text(UiStr.sKeyinroq)),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text(UiStr.sSozlamalarniOchish)),
        ],
      ),
    );
    if (open == true) await native.openA11y();
  }

  Future<void> _toggleZikrVol(BuildContext context, WidgetRef ref, bool on) async {
    final native = ref.read(nativeChannelProvider);
    await ref.read(zikrVolProvider.notifier).setOn(on);
    if (!on || await native.a11yOn() || !context.mounted) return;
    final open = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Zikr rejimi'),
        content: const Text(
          'Ovozni oshirish tugmasi 3 marta tez bosilsa ekran qorayib, zikr sanash rejimi ochiladi. '
          'Yana 3 marta bosilsa yopiladi. Bu har qanday holatda ishlashi uchun Maxsus imkoniyatlar '
          '(AccessibilityService) xizmatini yoqish kerak. Xizmat faqat \"Ovozni oshirish\" tugmasi '
          'bosilganini sanaydi. Ekrandagi matnlar o’qilmaydi, ma’lumot yig’ilmaydi va hech qayerga '
          'yuborilmaydi.\n\nSozlamalarda \"Madeena yordamchi tugma\" xizmatini yoqing.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text(UiStr.sKeyinroq)),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text(UiStr.sSozlamalarniOchish)),
        ],
      ),
    );
    if (open == true) await native.openA11y();
  }

  Future<void> _showConflictDialog(BuildContext context, WidgetRef ref, DriveConflictInfo conflict) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(UiStr.sMalumotlarFarqQiladi),
        content: Text(
          conflict.shrinkReason.isEmpty
              ? 'Telefondagi va Google’dagi nusxa (${conflict.remoteModified}) ikkalasi ham o’zgargan. Qaysi biri saqlansin?'
              : '${conflict.shrinkReason}\n\nO’zingiz o’chirgan bo’lsangiz, shu qurilmadagi nusxani tanlang. '
                  'Aks holda Google’dagini oling.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text(UiStr.sKeyinroq)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'local'),
            child: const Text(UiStr.sShuQurilmadagi),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'remote'),
            child: const Text(UiStr.sGoogledaginiOlish),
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
    if (hasPin) {
      final act = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text(UiStr.sPinQulf),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text(UiStr.sBekor)),
            TextButton(onPressed: () => Navigator.pop(ctx, 'off'), child: const Text(UiStr.sOchirish)),
            FilledButton(onPressed: () => Navigator.pop(ctx, 'change'), child: const Text(UiStr.sOzgartirish)),
          ],
        ),
      );
      if (act == 'off') {
        await prefs.remove('tracker-auth');
        return;
      }
      if (act != 'change' || !context.mounted) return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => PinLockScreen(
          setupMode: true,
          onPinSet: (pin) async {
            await prefs.setString(
              'tracker-auth',
              await PinHash.create(pin, (b) => ref.read(nativeChannelProvider).ksSign(b)),
            );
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
        Text(UiStr.sGuest, style: TextStyle(color: t.tx, fontSize: 20, fontWeight: FontWeight.w800)),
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
              backgroundColor: t.ac,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: drive.busy ? null : () => ref.read(driveSyncProvider.notifier).signIn(),
            icon: const Icon(Icons.login_rounded, size: 19),
            label: const Text(UiStr.sGoogleBilanKirish, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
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
                  Text(UiStr.sGoogleAkkaunt, style: TextStyle(color: t.mu, fontSize: 12)),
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
        if (drive.conflict != null) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _showConflictDialog(context, ref, drive.conflict!),
            icon: Icon(Icons.warning_amber_rounded, color: t.rd),
            label: const Text(UiStr.sZiddiyatniHalQilish),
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
                        } catch (err, stack) { AppLog.error(err, stack); }
                      },
                icon: const Icon(Icons.swap_horiz_rounded, size: 19),
                label: const Text(UiStr.sAlmashtirish, style: TextStyle(fontWeight: FontWeight.w700)),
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
                label: const Text(UiStr.sChiqish, style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
        TextButton(
          onPressed: drive.busy ? null : () => _confirmDeleteAccount(context, ref),
          child: Text(UiStr.delTitle, style: TextStyle(color: t.rd)),
        ),
      ],
    );
  }

  Future<void> _confirmDeleteAccount(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(UiStr.delTitle),
        content: const Text(UiStr.delBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text(UiStr.sBekor)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text(UiStr.sOchirish)),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(promoServiceProvider).deleteAccount();
      await ref.read(driveSyncProvider.notifier).signOut();
      messenger.showSnackBar(const SnackBar(content: Text(UiStr.delDone)));
    } catch (err, stack) {
      AppLog.error(err, stack, 'delete_account');
      messenger.showSnackBar(SnackBar(content: Text('$err')));
    }
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(UiStr.sAkkauntdanChiqish),
        content: const Text(
          UiStr.sMalumotGoogledaQoladiLekin,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text(UiStr.sBekor)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text(UiStr.sChiqish)),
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
    final zikrVolOn = ref.watch(zikrVolProvider);
    final hasPin = (prefsStore.getString('tracker-auth') ?? '').isNotEmpty;

    final cityName = PrayerLocation.byId(ref.watch(prayerCityProvider)).name;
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
                glyph: MadeenaGlyph.theme,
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
                        ('system', 'Tizim bo‘yicha'),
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
                glyph: MadeenaGlyph.pinLock,
                title: UiStr.sPinQulf,
                value: hasPin ? 'Yoqilgan' : 'O’chiq',
                onTap: () => _managePin(context, ref, hasPin),
              ),
              _PrefRow(
                glyph: MadeenaGlyph.notifications,
                title: UiStr.sBildirishnomalar,
                value: 'Sozlash',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const NotifSettingsScreen()),
                ),
              ),
              _PrefRow(
                glyph: MadeenaGlyph.assistButton,
                title: UiStr.sYordamchiTugma,
                value: assistOn ? 'Yoqilgan' : 'O’chiq',
                onTap: () => _toggleAssist(context, ref, !assistOn),
              ),
              if (assistOn)
                _PrefRow(
                  glyph: MadeenaGlyph.assistService,
                  title: 'Tugma xizmati (ilovadan tashqarida)',
                  value: 'Sozlash',
                  onTap: () => _toggleAssist(context, ref, true),
                ),
              _PrefRow(
                glyph: MadeenaGlyph.zikrMode,
                title: 'Zikr rejimi (ovoz tugmasi x3)',
                value: zikrVolOn ? 'Yoqilgan' : 'O’chiq',
                onTap: () => _toggleZikrVol(context, ref, !zikrVolOn),
              ),
              _PrefRow(
                glyph: MadeenaGlyph.city,
                title: UiStr.sShaharNamozVaqtlari,
                value: cityName,
                onTap: () => _pickCity(context, ref),
              ),
              _PrefRow(
                glyph: MadeenaGlyph.backup,
                title: UiStr.sZaxiraNusxaOlish,
                value: 'Faylga',
                onTap: () => _exportBackup(context, ref),
              ),
              _PrefRow(
                glyph: MadeenaGlyph.restore,
                title: UiStr.sZaxiradanTiklash,
                value: 'Fayldan',
                onTap: () => _importBackup(context, ref),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PrefRow extends StatelessWidget {
  final MadeenaGlyph glyph;
  final String title;
  final String value;
  final VoidCallback onTap;

  const _PrefRow({
    required this.glyph,
    required this.title,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: t.wsel,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: MadeenaIcon(glyph, size: 20),
      ),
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
                  Text(UiStr.sProfil, style: TextStyle(color: t.mu, fontSize: 12)),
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


String _two(int n) => n.toString().padLeft(2, '0');

void _pickCity(BuildContext context, WidgetRef ref) {
  final t = context.tokens;
  final current = ref.read(prayerCityProvider);
  showAppModal<void>(
    context: context,
    title: UiStr.sShaharNamozVaqtlari,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.6),
      child: ListView(
        shrinkWrap: true,
        children: kPrayerCities
            .map(
              (c) => ListTile(
                title: Text(c.name, style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                trailing: current == c.id ? Icon(Icons.check, color: t.ac) : null,
                onTap: () async {
                  final nav = Navigator.of(context);
                  final sp = ref.read(sharedPreferencesProvider);
                  final svc = ref.read(notifServiceProvider);
                  PrayerLocation.current = c;
                  ref.read(prayerCityProvider.notifier).state = c.id;
                  nav.pop();
                  try {
                    await sp.setString(PrayerLocation.prefKey, c.id);
                    // Bildirishnoma, vidjet va qulf ekrani yangi shahar vaqtlari bilan qayta rejalanadi.
                    await svc.syncLivePrayerNotification();
                    await svc.syncAllNotifications();
                  } catch (err, stack) { AppLog.error(err, stack); }
                },
              ),
            )
            .toList(),
      ),
    ),
  );
}

Future<void> _exportBackup(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final json = await ref.read(migrationServiceProvider).exportSnapshotJson();
    final dir = await getTemporaryDirectory();
    final d = DateTime.now();
    final file = File('${dir.path}/madeena-zaxira-${d.year}-${_two(d.month)}-${_two(d.day)}.json');
    await file.writeAsString(json);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/json')],
      subject: 'Madeena zaxira nusxasi',
    );
  } catch (caughtError, caughtStack) {
    AppLog.error(caughtError, caughtStack, 'settings_screen');
    messenger.showSnackBar(const SnackBar(content: Text(UiStr.sZaxiraNusxaYaratibBolmadi)));
  }
}

Future<void> _importBackup(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final picked = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: UiStr.sJson, extensions: ['json'], mimeTypes: ['application/json']),
      ],
    );
    if (picked == null) return;
    final raw = await picked.readAsString();
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(UiStr.sZaxiradanTiklash),
        content: const Text(UiStr.sFayldagiMalumotlarJoriyMalumot),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text(UiStr.sBekorQilish)),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text(UiStr.sTiklash)),
        ],
      ),
    );
    if (ok != true) return;
    final n = await ref.read(migrationServiceProvider).importSnapshotJson(raw);
    ref.invalidate(prefsProvider);
    ref.invalidate(focusProvider);
    ref.invalidate(profileProvider);
    ref.invalidate(homeTimelineProvider);
    ref.read(homeTimelineProvider.notifier);
    ref.read(assistProvider.notifier).pull();
    ref.read(notifServiceProvider).syncLivePrayerNotification();
    if (!context.mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('Tiklandi: $n ta yozuv. Barcha bo‘limlar yangilandi.')),
    );
  } on FormatException {
    messenger.showSnackBar(const SnackBar(content: Text(UiStr.sFaylFormatiNotogri)));
  } catch (caughtError, caughtStack) {
    AppLog.error(caughtError, caughtStack, 'settings_screen');
    messenger.showSnackBar(const SnackBar(content: Text(UiStr.sTiklabBolmadi)));
  }
}
