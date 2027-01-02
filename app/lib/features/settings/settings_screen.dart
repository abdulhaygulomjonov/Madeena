import '../../core/utils/perf.dart';
import 'package:flutter/services.dart';
import '../../core/user_error.dart';
import '../../core/app_log.dart';
import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/cloud/crash_reporter.dart';
import '../../core/cloud/cloud_sync_service.dart';
import 'switch_account_dialog.dart';
import '../../core/cloud/account_sync.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/migration_service.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/storage/original_import.dart';
import '../../core/storage/unified_store.dart';
import '../../core/storage/table_trash.dart';
import '../../core/models/keys.dart';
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
part 'settings_widgets.dart';
part 'settings_profile_tile.dart';

/// Tanlangan shahar identifikatori: qator qiymati shundan yangilanadi.
final prayerCityProvider = StateProvider<String>((ref) => PrayerLocation.current.id);

final crashReportProvider = StateProvider<bool>((ref) => CrashReporter.enabled);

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
      if (act == null || !context.mounted) return;
      // O'chirish ham, almashtirish ham joriy PINni talab qiladi.
      final verified = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (ctx) => PinLockScreen(onVerified: () => Navigator.of(ctx).pop(true)),
        ),
      );
      if (verified != true || !context.mounted) return;
      if (act == 'off') {
        await prefs.remove('tracker-auth');
        return;
      }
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

  Widget _guestCard(BuildContext context, WidgetRef ref, AppTokens t, AccountSyncState drive) {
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
              foregroundColor: t.onAc,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: drive.busy
                ? null
                : () => ref.read(accountSyncProvider.notifier).signIn(
                      confirmSwitch: (a, b) => confirmAccountSwitch(context, a, b),
                    ),
            icon: const Icon(Icons.login_rounded, size: 19),
            label: const Text(UiStr.sGoogleBilanKirish, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
          ),
        ),
      ],
    );
  }

  Widget _linkedCard(BuildContext context, WidgetRef ref, AppTokens t, AccountSyncState drive, UserPrefs prefs) {
    final notifier = ref.read(accountSyncProvider.notifier);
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
        // Ziddiyat oynasi o'chirilgan (Firestore asosiy sinxron).
        // Eski conflict holati bo'lsa ham ko'rsatilmaydi.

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
                          await notifier.switchAccount(
                            confirmSwitch: (a, b) => confirmAccountSwitch(context, a, b),
                          );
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
      final cloud = ref.read(cloudSyncProvider.notifier);
      final promo = ref.read(promoServiceProvider);
      await ref.read(accountSyncProvider.notifier).deleteAccountData(() async {
        await cloud.deleteAllCloudData();
        await promo.deleteAccount();
      });
      messenger.showSnackBar(const SnackBar(content: Text(UiStr.delDone)));
    } catch (err, stack) {
      AppLog.error(err, stack, 'delete_account');
      messenger.showSnackBar(SnackBar(content: Text(userError(err))));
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
    if (ok == true) await ref.read(accountSyncProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final prefs = ref.watch(prefsProvider);
    final prefsStore = ref.watch(prefsStoreProvider);
    final drive = ref.watch(accountSyncProvider);
    final assistOn = ref.watch(assistProvider.select((s) => s.on));
    final zikrVolOn = ref.watch(zikrVolProvider);
    final hasPin = (prefsStore.getString('tracker-auth') ?? '').isNotEmpty;

    final cityId = ref.watch(prayerCityProvider);
    final storedCity = ref.watch(sharedPreferencesProvider).getString(PrayerLocation.prefKey);
    final cityName = PrayerLocation.unknown(storedCity) ? 'Qayta tanlang' : PrayerLocation.byId(cityId).name;
    final exactOff = ref.watch(exactAlarmProvider).valueOrNull == false;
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
          // Bosish effekti yumaloq burchaklardan tashqariga chiqmasin.
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Material(
              type: MaterialType.transparency,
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
              if (exactOff)
                _PrefRow(
                  glyph: MadeenaGlyph.notifications,
                  title: 'Aniq eslatma',
                  value: 'Ruxsat bering',
                  onTap: () => ref.read(nativeChannelProvider).exactSettings(),
                ),
              _PrefRow(
                glyph: MadeenaGlyph.city,
                title: 'Namoz vaqtini tuzatish',
                value: PrayerLocation.adjust.any((m) => m != 0) ? 'Bor' : 'Yo’q',
                onTap: () => _adjustPrayer(context, ref),
              ),
              _PrefRow(
                glyph: MadeenaGlyph.notifications,
                title: 'Xato hisobotlari',
                value: ref.watch(crashReportProvider) ? 'Yoqilgan' : 'O’chiq',
                onTap: () {
                  final on = !CrashReporter.enabled;
                  CrashReporter.enabled = on;
                  ref.read(crashReportProvider.notifier).state = on;
                  if (on) {
                    prefsStore.remove(CrashReporter.offKey);
                  } else {
                    prefsStore.setString(CrashReporter.offKey, '1');
                  }
                },
              ),
              _PrefRow(
                glyph: MadeenaGlyph.assistButton,
                title: UiStr.sYordamchiTugma,
                value: assistOn ? 'Yoqilgan' : 'O’chiq',
                onTap: () => _toggleAssist(context, ref, !assistOn),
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
                value: _backupAge(prefsStore.getString(_lastExportKey), drive.linked),
                onTap: () => _exportBackup(context, ref),
              ),
              _PrefRow(
                glyph: MadeenaGlyph.restore,
                title: UiStr.sZaxiradanTiklash,
                value: 'Fayldan',
                onTap: () => _importBackup(context, ref),
              ),
              _PrefRow(
                glyph: MadeenaGlyph.restore,
                title: 'Tarixdan tiklash',
                value: '14 kun',
                onTap: () => _restoreHistory(context, ref),
              ),
              _PrefRow(
                glyph: MadeenaGlyph.restore,
                title: 'Savat',
                value: '30 kun',
                onTap: () => _openTrash(context, ref),
              ),
            ],
          ),
            ),
          ),
        ),
        ListTile(
          title: const Text('Tezlik hisoboti'),
          subtitle: const Text('Nusxa olish uchun bosing. Uzoq bossangiz, qaytadan boshlanadi.'),
          onTap: () async {
            final text = Perf.report(prefsStore.getString('db-test') ?? '-');
            await Clipboard.setData(ClipboardData(text: text));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Hisobot nusxalandi')));
            }
          },
          onLongPress: () {
            Perf.reset();
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('O‘lchash qaytadan boshlandi')));
          },
        ),
      ],
    );
  }
}

