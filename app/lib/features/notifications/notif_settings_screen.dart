import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/widgets/modal_sheet.dart';
import 'memo_store.dart';
import 'notif_service.dart';
import 'push_tile.dart';
import '../../app/l10n/strings_ui.dart';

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
      if (ps['notif'] == false) await ref.read(nativeChannelProvider).perm('notif');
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
          const PushTile(),
          const SizedBox(height: 14),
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
                      if (ps['notif'] == false) await native.perm('notif');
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
                      if (ps['overlay'] == false) {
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


class _MemoResult {
  final Memo? memo;
  final bool delete;
  const _MemoResult.save(Memo m)
      : memo = m,
        delete = false;
  const _MemoResult.remove()
      : memo = null,
        delete = true;
}

/// Maxsus bildirishnomani yaratish / tahrirlash oynasi.
class _MemoDialog extends StatefulWidget {
  final Memo? initial;
  const _MemoDialog({this.initial});

  @override
  State<_MemoDialog> createState() => _MemoDialogState();
}

class _MemoDialogState extends State<_MemoDialog> {
  late final TextEditingController _text;
  late final TextEditingController _step;
  late List<String> _times;
  var _from = const TimeOfDay(hour: 8, minute: 0);
  var _to = const TimeOfDay(hour: 20, minute: 0);
  bool _showAll = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.initial?.text ?? '');
    _step = TextEditingController(text: '60');
    _times = [...?widget.initial?.times];
  }

  @override
  void dispose() {
    _text.dispose();
    _step.dispose();
    super.dispose();
  }

  String _fmt(TimeOfDay x) => '${x.hour.toString().padLeft(2, '0')}:${x.minute.toString().padLeft(2, '0')}';

  Future<TimeOfDay?> _pick(TimeOfDay init) => showTimePicker(
        context: context,
        initialTime: init,
        builder: (c, w) => MediaQuery(
          data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
          child: w!,
        ),
      );

  void _add(Iterable<String> v) => setState(() {
        _times = {..._times, ...v}.toList()..sort();
        if (_times.length > kMemoMaxTimes) _times = _times.take(kMemoMaxTimes).toList();
        _error = null;
      });

  void _save() {
    if (_text.text.trim().isEmpty) return setState(() => _error = 'Matnni yozing');
    if (_times.isEmpty) return setState(() => _error = 'Kamida bitta vaqt qo’shing');
    Navigator.pop(context, _MemoResult.save(Memo(id: 0, text: _text.text.trim(), times: _times)));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final big = _times.length > 50 && !_showAll;
    final shown = big ? _times.take(12).toList() : _times;
    Widget small(String label, VoidCallback onTap, {bool filled = false}) => OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            foregroundColor: filled ? t.onAc : t.ac,
            backgroundColor: filled ? t.ac : null,
            side: BorderSide(color: t.ac),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
        );
    return Dialog(
      backgroundColor: t.card,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(UiStr.sMaxsusBildirishnoma, style: TextStyle(color: t.tx, fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              minLines: 3,
              maxLines: 6,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(color: t.tx, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                labelText: UiStr.sMatn,
                hintText: UiStr.sMasalanEyNafsOlim,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
            const SizedBox(height: 8),
            Text(UiStr.sVaqtlar, style: TextStyle(color: t.tx, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            small('+ Vaqt qo’shish', () async {
              final v = await _pick(TimeOfDay.now());
              if (mounted && v != null) _add([_fmt(v)]);
            }),
            const SizedBox(height: 12),
            Text(UiStr.sOraliqBoyichaToldirish, style: TextStyle(color: t.tx, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                  child: small('dan ${_fmt(_from)}', () async {
                final v = await _pick(_from);
                if (mounted && v != null) setState(() => _from = v);
              })),
              const SizedBox(width: 6),
              Expanded(
                  child: small('gacha ${_fmt(_to)}', () async {
                final v = await _pick(_to);
                if (mounted && v != null) setState(() => _to = v);
              })),
              const SizedBox(width: 6),
              SizedBox(
                width: 76,
                child: TextField(
                  controller: _step,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  maxLength: 4,
                  decoration: InputDecoration(
                    labelText: UiStr.sDaq,
                    counterText: '',
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            small('Oraliqni qo’shish', () {
              final st = int.tryParse(_step.text) ?? 0;
              final a = _from.hour * 60 + _from.minute, b = _to.hour * 60 + _to.minute;
              if (st <= 0) return setState(() => _error = 'Qadamni (daqiqa) kiriting');
              if (b < a) return setState(() => _error = 'Tugash vaqti boshlanishdan keyin bo’lsin');
              _add(memoRange(a, b, st));
            }),
            const SizedBox(height: 12),
            if (_times.isEmpty)
              Text(UiStr.sHaliVaqtQoshilmagan, style: TextStyle(color: t.mu, fontSize: 13))
            else
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final x in shown)
                  InputChip(
                    label: Text(x, style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                    backgroundColor: t.bd,
                    onDeleted: () => setState(() => _times.remove(x)),
                  ),
              ]),
            if (big)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(children: [
                  Expanded(
                      child: Text('… jami ${_times.length} ta vaqt (${_times.length - 12} tasi yashirilgan)',
                          style: TextStyle(color: t.mu, fontSize: 12))),
                  TextButton(onPressed: () => setState(() => _showAll = true), child: const Text(UiStr.sHammasi)),
                ]),
              )
            else if (_times.length > 50)
              TextButton(onPressed: () => setState(() => _showAll = false), child: const Text(UiStr.sYashirish)),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: const TextStyle(color: Color(0xFFD64545), fontWeight: FontWeight.w700)),
              ),
            const SizedBox(height: 14),
            small('Saqlash', _save, filled: true),
            if (widget.initial != null) ...[
              const SizedBox(height: 6),
              small('O’chirish', () => Navigator.pop(context, const _MemoResult.remove())),
            ],
            const SizedBox(height: 6),
            small('Bekor', () => Navigator.pop(context)),
          ]),
        ),
      ),
    );
  }
}
