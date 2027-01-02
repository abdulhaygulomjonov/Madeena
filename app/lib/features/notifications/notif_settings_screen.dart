import '../../core/models/keys.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/widgets/modal_sheet.dart';
import 'memo_store.dart';
import 'notif_service.dart';
import '../../app/l10n/strings_ui.dart';
part 'notif_settings_dialog.dart';

class NotifSettingsScreen extends ConsumerStatefulWidget {
  const NotifSettingsScreen({super.key});

  @override
  ConsumerState<NotifSettingsScreen> createState() => _NotifSettingsScreenState();
}

class _NotifSettingsScreenState extends ConsumerState<NotifSettingsScreen> {
  bool _liveOn = true;
  bool _prayerOn = true;
  bool _keepOn = true;
  bool _lockScrOn = false;
  List<Memo> _memos = const [];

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
    if (!mounted) return;
    setState(() {
      _memos = MemoStore(prefs).load();
      _liveOn = prefs.getBool('live-notif-on', defaultValue: true);
      _prayerOn = prefs.getBool('prayer-notif-on', defaultValue: true);
      _keepOn = keep;
      _lockScrOn = lockScr;
    });
  }

  MemoStore get _memoStore => MemoStore(ref.read(prefsStoreProvider));

  Future<void> _memosChanged({bool askPerm = false}) async {
    if (!mounted) return;
    setState(() => _memos = _memoStore.load());
    if (askPerm) {
      final ps = await ref.read(nativeChannelProvider).permState();
      if (ps[K.notif] == false) await ref.read(nativeChannelProvider).perm('notif');
    }
    await ref.read(notifServiceProvider).syncAllNotifications();
  }

  Future<void> _editMemo(Memo? m) async {
    final res = await showDialog<_MemoResult>(
      context: context,
      barrierColor: const Color(0x7350301D),
      builder: (_) => _MemoDialog(initial: m),
    );
    if (res == null) return;
    if (res.delete && m != null) {
      await _memoStore.remove(m.id);
      await _memosChanged();
      return;
    }
    final memo = res.memo;
    if (memo == null) return;
    await _memoStore.upsert(Memo(id: m?.id ?? 0, text: memo.text, times: memo.times, on: m?.on ?? true));
    await _memosChanged(askPerm: true);
  }

  Widget _memoSection(AppTokens t) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 22),
      Text(UiStr.sMaxsusBildirishnoma, style: TextStyle(color: t.tx, fontSize: 17, fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      Text(UiStr.sOzingizYozganMatnKunning,
          style: TextStyle(color: t.mu, fontSize: 12.5)),
      const SizedBox(height: 8),
      Container(
        decoration: BoxDecoration(color: t.card, borderRadius: BorderRadius.circular(22), border: Border.all(color: t.bd)),
        child: Column(children: [
          for (final m in _memos) ...[
            ListTile(
              onTap: () => _editMemo(m),
              title: Text(m.text.isEmpty ? '(matn yo’q)' : m.text,
                  style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
              subtitle: Text(
                  m.times.isEmpty
                      ? 'Vaqt qo’shilmagan'
                      : '${m.times.length} ta vaqt: ${m.times.take(6).join(', ')}${m.times.length > 6 ? '…' : ''}',
                  style: TextStyle(color: t.mu, fontSize: 12.5)),
              trailing: Switch(
                value: m.on,
                activeColor: t.ac,
                onChanged: (v) async {
                  await _memoStore.setOn(m.id, v);
                  await _memosChanged(askPerm: v);
                },
              ),
            ),
            Divider(height: 1, color: t.bd),
          ],
          ListTile(
            onTap: () => _editMemo(null),
            leading: Icon(Icons.add_rounded, color: t.ac),
            title: Text(UiStr.sYangiMaxsusBildirishnoma, style: TextStyle(color: t.ac, fontWeight: FontWeight.w800)),
          ),
        ]),
      ),
    ]);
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
        title: const Text(UiStr.sBildirishnomalar, style: TextStyle(fontWeight: FontWeight.w800)),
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
                  title: Text(UiStr.sJonliNamozBildirishnomasi, style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                  subtitle: Text(UiStr.sKeyingiNamozgachaQolganVaqt, style: TextStyle(color: t.mu, fontSize: 12.5)),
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
                  title: Text(UiStr.sNamozVaqtiBildirishnomasi, style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                  subtitle: Text(UiStr.sHarBirNamozVaqti, style: TextStyle(color: t.mu, fontSize: 12.5)),
                  value: _prayerOn,
                  activeColor: t.ac,
                  onChanged: (v) async {
                    setState(() => _prayerOn = v);
                    await ref.read(prefsStoreProvider).setBool('prayer-notif-on', v);
                    if (v) {
                      final ps = await native.permState();
                      if (ps[K.notif] == false) await native.perm('notif');
                    }
                    await notifSvc.syncAllNotifications();
                  },
                ),
                Divider(height: 1, color: t.bd),
                SwitchListTile(
                  title: Text(UiStr.sFondaIshlashXizmati, style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                  subtitle: Text(UiStr.sEslatmalarOzVaqtidaKelishi, style: TextStyle(color: t.mu, fontSize: 12.5)),
                  value: _keepOn,
                  activeColor: t.ac,
                  onChanged: (v) async {
                    setState(() => _keepOn = v);
                    await native.setKeep(v);
                  },
                ),
                Divider(height: 1, color: t.bd),
                SwitchListTile(
                  title: Text(UiStr.sQulflashEkraniTimelinei, style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                  value: _lockScrOn,
                  activeColor: t.ac,
                  onChanged: (v) async {
                    setState(() => _lockScrOn = v);
                    await native.setLockScr(v);
                    if (v) {
                      // Fonda qulf ekranini ochish uchun "boshqa ilovalar ustida ko'rsatish" ruxsati kerak.
                      final ps = await native.permState();
                      if (!mounted) return;
                      if (ps[K.overlay] == false) {
                        showAppToast(
                          context,
                          'Qulf ekrani doim chiqishi uchun “Boshqa ilovalar ustida ko’rsatish” ruxsatini yoqing',
                        );
                        await native.perm('overlay');
                      }
                    }
                  },
                ),
                if (_lockScrOn)
                  ListTile(
                    title: Text(UiStr.sQulfEkraniniSinabKorish, style: TextStyle(color: t.ac, fontWeight: FontWeight.w700)),
                    trailing: Icon(Icons.open_in_new_rounded, color: t.ac),
                    onTap: () => native.lockScrTest(),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: t.bd),
            ),
            child: Column(children: [
              ListTile(
                title: Text('Eslatmalar kechiksa: batareya', style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                subtitle: Text('Ro’yxatda “All apps” ni tanlab, Madeena’ga ruxsat bering',
                    style: TextStyle(color: t.mu, fontSize: 12.5)),
                trailing: Icon(Icons.open_in_new_rounded, color: t.ac),
                onTap: () => native.perm('battery'),
              ),
              Divider(height: 1, color: t.bd),
              ListTile(
                title: Text('Avtomatik ishga tushish', style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                subtitle: Text('Telefon qayta yonganda eslatmalar tiklanishi uchun',
                    style: TextStyle(color: t.mu, fontSize: 12.5)),
                trailing: Icon(Icons.open_in_new_rounded, color: t.ac),
                onTap: () => native.perm('auto'),
              ),
            ]),
          ),
          _memoSection(t),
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
            label: const Text(UiStr.sSinovBildirishnomasi5s, style: TextStyle(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => native.notifSettings(),
            child: Text(UiStr.sTizimBildirishnomaSozlamalari, style: TextStyle(color: t.ac)),
          ),
        ],
      ),
    );
  }
}
