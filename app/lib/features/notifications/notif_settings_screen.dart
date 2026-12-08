import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/widgets/modal_sheet.dart';
import 'notif_service.dart';

class NotifSettingsScreen extends ConsumerStatefulWidget {
  const NotifSettingsScreen({super.key});

  @override
  ConsumerState<NotifSettingsScreen> createState() => _NotifSettingsScreenState();
}

class _NotifSettingsScreenState extends ConsumerState<NotifSettingsScreen> {
  bool _liveOn = true;
  bool _keepOn = true;
  bool _lockScrOn = false;
  String _soundName = '';
  double _vol = 100;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final native = ref.read(nativeChannelProvider);
    final prefs = ref.read(prefsStoreProvider);
    final keep = await native.getKeep();
    final lockScr = await native.getLockScr();
    final snd = await ref.read(notifServiceProvider).getSoundInfo();
    if (!mounted) return;
    setState(() {
      _liveOn = prefs.getBool('live-notif-on', defaultValue: true);
      _keepOn = keep;
      _lockScrOn = lockScr;
      _vol = (snd['vol'] as num?)?.toDouble() ?? 100;
      _soundName = (snd['name']?.toString() ?? '').isEmpty ? 'Standart' : snd['name'].toString();
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final native = ref.read(nativeChannelProvider);
    final notifSvc = ref.read(notifServiceProvider);

    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: t.bg,
        foregroundColor: t.tx,
        title: const Text('Bildirishnomalar', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Container(
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: t.bd),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  title: Text('Jonli namoz bildirishnomasi', style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                  subtitle: Text('Keyingi namozgacha qolgan vaqt panelda turadi', style: TextStyle(color: t.mu, fontSize: 12.5)),
                  value: _liveOn,
                  activeColor: t.ac,
                  onChanged: (v) async {
                    setState(() => _liveOn = v);
                    final res = await notifSvc.syncLivePrayerNotification(enableOverride: v);
                    if (mounted) showAppToast(context, 'Jonli bildirishnoma: $res');
                  },
                ),
                Divider(height: 1, color: t.bd),
                SwitchListTile(
                  title: Text('Fonda ishlash xizmati', style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                  subtitle: Text('Signallar o’chib qolmasligi uchun', style: TextStyle(color: t.mu, fontSize: 12.5)),
                  value: _keepOn,
                  activeColor: t.ac,
                  onChanged: (v) async {
                    setState(() => _keepOn = v);
                    await native.setKeep(v);
                  },
                ),
                Divider(height: 1, color: t.bd),
                SwitchListTile(
                  title: Text('Qulflash ekrani Timeline’i', style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                  value: _lockScrOn,
                  activeColor: t.ac,
                  onChanged: (v) async {
                    setState(() => _lockScrOn = v);
                    await native.setLockScr(v);
                  },
                ),
                if (_lockScrOn)
                  ListTile(
                    title: Text('Qulf ekranini sinab ko’rish', style: TextStyle(color: t.ac, fontWeight: FontWeight.w700)),
                    trailing: Icon(Icons.open_in_new_rounded, color: t.ac),
                    onTap: () => native.lockScrTest(),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: t.bd),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Budilnik ovozi: $_soundName', style: TextStyle(color: t.tx, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Slider(
                  value: _vol,
                  min: 10,
                  max: 100,
                  activeColor: t.ac,
                  onChanged: (v) => setState(() => _vol = v),
                  onChangeEnd: (v) => notifSvc.setVolume(v.round()),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(onPressed: () => native.soundPick(), child: const Text('Musiqa tanlash')),
                    OutlinedButton(onPressed: () => native.soundPreview(), child: const Text('Eshitib ko’rish')),
                    OutlinedButton(
                      onPressed: () async {
                        await native.soundClear();
                        await _load();
                      },
                      child: const Text('Tozalash'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: t.ac,
              foregroundColor: t.onAc,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            onPressed: () async {
              await notifSvc.syncAllNotifications();
              final ok = await notifSvc.sendTestNotification();
              if (mounted) {
                showAppToast(
                  context,
                  ok ? '5 soniyadan keyin sinov bildirishnomasi chiqadi' : 'Bildirishnoma ruxsati berilmagan',
                );
              }
            },
            icon: const Icon(Icons.notifications_active_outlined),
            label: const Text('Sinov bildirishnomasi (5s)', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => native.notifSettings(),
            child: Text('Tizim bildirishnoma sozlamalari', style: TextStyle(color: t.ac)),
          ),
        ],
      ),
    );
  }
}
