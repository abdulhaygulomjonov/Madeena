part of 'settings_screen.dart';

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
    final drive = ref.watch(accountSyncProvider);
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
