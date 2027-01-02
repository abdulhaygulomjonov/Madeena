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
          // Katta shriftda qiymat qatorni to'ldirib yubormasin.
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.28),
            child: Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: t.mu, fontSize: 13.5)),
          ),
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
            .toList()
          ..add(
            ListTile(
              title: Text('Koordinata kiritish', style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
              trailing: current == 'custom' ? Icon(Icons.check, color: t.ac) : null,
              onTap: () => _enterCoords(context, ref),
            ),
          ),
      ),
    ),
  );
}

/// Bildirishnoma va vidjetlarni yangi vaqtlar bilan qayta rejalaydi.
Future<void> _reschedulePrayer(NotifService svc) async {
  try {
    await svc.syncLivePrayerNotification();
    await svc.syncAllNotifications();
  } catch (err, stack) {
    AppLog.error(err, stack);
  }
}

Future<void> _enterCoords(BuildContext context, WidgetRef ref) async {
  final sp = ref.read(sharedPreferencesProvider);
  final svc = ref.read(notifServiceProvider);
  final city = ref.read(prayerCityProvider.notifier);
  var raw = sp.getString(PrayerLocation.customKey) ?? '';
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('Koordinata (O’zbekiston)'),
      content: TextFormField(
        initialValue: raw,
        decoration: const InputDecoration(hintText: '41.31, 69.28'),
        onChanged: (v) => raw = v,
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text(UiStr.sBekor)),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Saqlash')),
      ],
    ),
  );
  final c = PrayerLocation.parseCustom(raw);
  if (ok != true || c == null) return; // noto'g'ri qiymat qabul qilinmaydi
  PrayerLocation.custom = c;
  PrayerLocation.current = c;
  await sp.setString(PrayerLocation.customKey, raw);
  await sp.setString(PrayerLocation.prefKey, c.id);
  city.state = c.id;
  if (context.mounted) Navigator.of(context).pop();
  await _reschedulePrayer(svc);
}

void _adjustPrayer(BuildContext context, WidgetRef ref) {
  final sp = ref.read(sharedPreferencesProvider);
  final svc = ref.read(notifServiceProvider);
  const names = ['Bomdod', 'Peshin', 'Asr', 'Shom', 'Xufton'];
  showAppModal<void>(
    context: context,
    title: 'Namoz vaqtini tuzatish (daqiqa)',
    child: StatefulBuilder(
      builder: (ctx, refresh) {
        void change(int i, int by) {
          final next = [...PrayerLocation.adjust];
          next[i] = (next[i] + by).clamp(-30, 30);
          refresh(() => PrayerLocation.adjust = next);
          sp.setString(PrayerLocation.adjustKey, next.join(','));
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 5; i++)
              Row(
                children: [
                  Expanded(child: Text(names[i], style: TextStyle(color: ctx.tokens.tx))),
                  IconButton(onPressed: () => change(i, -1), icon: const Icon(Icons.remove)),
                  Text('${PrayerLocation.adjust[i]}', style: TextStyle(color: ctx.tokens.tx)),
                  IconButton(onPressed: () => change(i, 1), icon: const Icon(Icons.add)),
                ],
              ),
          ],
        );
      },
    ),
  ).then((_) => _reschedulePrayer(svc));
}

/// `pg-` prefiksi: bu yozuv sinxronni ishga tushirmaydi.
const _lastExportKey = 'pg-last-export';

/// Akkauntsiz foydalanuvchiga zaxira eskirganini ko'rsatadi.
String _backupAge(String? raw, bool linked) {
  final ms = int.tryParse(raw ?? '');
  if (ms == null) return linked ? 'Faylga' : 'Yo’q!';
  final days = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms)).inDays;
  if (!linked && days >= 14) return '$days kun oldin!';
  return days == 0 ? 'Bugun' : '$days kun oldin';
}

Future<void> _exportBackup(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final json = await ref.read(migrationServiceProvider).exportSnapshotJson();
    final dir = await getTemporaryDirectory();
    final d = DateTime.now();
    final file = File('${dir.path}/madeena-zaxira-${d.year}-${_two(d.month)}-${_two(d.day)}.json');
    await file.writeAsString(json);
    final result = await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/json')],
      subject: 'Madeena zaxira nusxasi',
    );
    if (result.status != ShareResultStatus.dismissed) {
      await ref.read(prefsStoreProvider).setString(
          _lastExportKey, '${DateTime.now().millisecondsSinceEpoch}');
      if (context.mounted) (context as Element).markNeedsBuild();
    }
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

String _snapLabel(File f) {
  final m = RegExp(r'snap_(\d{4})(\d{2})(\d{2})').firstMatch(f.path);
  return m == null ? f.path : '${m[3]}.${m[2]}.${m[1]}';
}

Future<void> _restoreHistory(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final store = ref.read(unifiedStoreProvider);
  try {
    final snaps = await listSnapshots();
    if (!context.mounted) return;
    if (snaps.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('Hali nusxa yo’q')));
      return;
    }
    final picked = await showDialog<File>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Qaysi kunga qaytarilsin?'),
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text('Sanalar, jadvallar, vaqt bloklari va zikr o’sha kundagi holatga qaytadi.'),
          ),
          for (final f in snaps)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, f),
              child: Text(_snapLabel(f)),
            ),
        ],
      ),
    );
    if (picked == null) return;
    await store.ensureLoaded();
    final env = await readSnapshot(picked);
    if (env == null) throw const FormatException('Nusxa o’qilmadi');
    env[K.data] = UnifiedStore.gNorm(Map<String, Object?>.from(env[K.data] as Map));
    env[K.ls] = store.ls; // joriy sozlamalar o'zgarmaydi
    await store.saveEdited(env);
    messenger.showSnackBar(const SnackBar(content: Text('Tiklandi. Ilovani qayta oching.')));
  } catch (err, st) {
    AppLog.error(err, st, 'settings_screen');
    messenger.showSnackBar(const SnackBar(content: Text('Tiklab bo’lmadi')));
  }
}

Future<void> _openTrash(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final tasks = ref.read(homeTimelineProvider.notifier);
  try {
    final prefs = ref.read(prefsStoreProvider);
    final store = ref.read(unifiedStoreProvider);
    final tables = tableTrash(prefs).reversed.toList();
    final items = tasks.trash().reversed.toList();
    if (items.isEmpty && tables.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('Savat bo’sh')));
      return;
    }
    final at = await showDialog<int>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Qaytarish uchun tanlang'),
        children: [
          for (final e in tables)
            SimpleDialogOption(
              // Manfiy qiymat jadvalni bildiradi.
              onPressed: () => Navigator.pop(c, -(e[K.at] as int)),
              child: Text('Jadval: ${(e[K.items] as Map)[K.n]}'),
            ),
          for (final e in items)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, e[K.at] as int),
              child: Text('${(e[K.items] as Map)[K.t]}'),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(c, 0), // 0 = savatni tozalash
            child: const Text('Savatni tozalash', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (at == null) return;
    if (at == 0) {
      if (!context.mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Savat butunlay tozalansinmi?'),
          content: const Text('Bu amalni qaytarib bo’lmaydi.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Bekor qilish')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Tozalash')),
          ],
        ),
      );
      if (ok != true) return;
      await prefs.remove('pg-trash');
      await prefs.remove('pg-trash-tb');
      messenger.showSnackBar(const SnackBar(content: Text('Savat tozalandi')));
      return;
    }
    if (at < 0) {
      await restoreTable(prefs, store, -at, DateTime.now().millisecondsSinceEpoch);
    } else {
      await tasks.restoreTrash(at);
    }
    messenger.showSnackBar(const SnackBar(content: Text('Qaytarildi')));
  } catch (err, st) {
    AppLog.error(err, st, 'settings_screen');
    messenger.showSnackBar(const SnackBar(content: Text('Qaytarib bo’lmadi')));
  }
}
