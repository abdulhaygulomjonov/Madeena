import '../../core/models/keys.dart';
import '../../core/app_log.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/router.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';
import 'assist_store.dart';
import '../../app/l10n/strings_ui.dart';

const _siteTq = 'https://abdulhaygulomjonov.github.io/Tibbul-qulub/';
const _siteIb = 'https://abdulhaygulomjonov.github.io/ibn-sina-academy/';

const _sysPkgs = <String, List<String>>{
  K.ph: [
    'com.google.android.dialer', 'com.samsung.android.dialer', 'com.android.dialer',
    'com.oplus.dialer', 'com.huawei.contacts', 'com.android.contacts',
    'com.asus.contacts', 'com.motorola.dialer',
  ],
  K.sm: [
    'com.google.android.apps.messaging', 'com.samsung.android.messaging', 'com.android.mms',
    'com.android.messaging', 'com.huawei.message', 'com.oplus.mms', 'com.asus.message',
  ],
  K.cm: [
    'com.android.camera', 'com.android.camera2', 'com.oplus.camera', 'com.oppo.camera',
    'com.coloros.camera', 'com.google.android.GoogleCamera', 'com.sec.android.app.camera',
    'com.huawei.camera', 'com.motorola.camera3', 'com.asus.camera',
  ],
};

final _sysNames = <String, RegExp>{
  K.ph: RegExp(r'^(telefon|phone|dialer|qo.?ng.?iroqlar?|calls?)$', caseSensitive: false),
  K.sm: RegExp(r'^(sms|xabarlar|xabar|messages|messaging|message)$', caseSensitive: false),
  K.cm: RegExp(r'^(camera|kamera)$', caseSensitive: false),
};

const _sysTitles = {K.ph: 'Telefon', K.sm: 'SMS', K.cm: 'Kamera'};

final _iconCache = <String, Uint8List>{};

Future<Uint8List?> _loadIcon(NativeChannel native, String pkg) async {
  final cached = _iconCache[pkg];
  if (cached != null) return cached;
  final uri = await native.appIcon(pkg);
  final comma = uri.indexOf(',');
  if (!uri.startsWith('data:image/') || comma < 0) return null;
  try {
    return _iconCache[pkg] = base64Decode(uri.substring(comma + 1).replaceAll(RegExp(r'\s'), ''));
  } catch (caughtError, caughtStack) {
    AppLog.error(caughtError, caughtStack, 'assist_panel');
    return null;
  }
}

class _PkgIcon extends ConsumerStatefulWidget {
  final String pkg;
  const _PkgIcon(this.pkg, {super.key});

  @override
  ConsumerState<_PkgIcon> createState() => _PkgIconState();
}

class _PkgIconState extends ConsumerState<_PkgIcon> {
  late final Future<Uint8List?> _icon = _loadIcon(ref.read(nativeChannelProvider), widget.pkg);

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 40,
        height: 40,
        child: FutureBuilder<Uint8List?>(
          future: _icon,
          builder: (context, snap) => snap.data == null
              ? Icon(Icons.crop_square_rounded, color: context.tokens.ac)
              : Image.memory(snap.data!, gaplessPlayback: true),
        ),
      );
}

Future<void> showAssistPanel(BuildContext context) => showDialog<void>(
      context: context,
      barrierColor: const Color(0x520C121E),
      builder: (_) => const _AssistPanel(),
    );

class _AssistPanel extends ConsumerStatefulWidget {
  const _AssistPanel();

  @override
  ConsumerState<_AssistPanel> createState() => _AssistPanelState();
}

class _AssistPanelState extends ConsumerState<_AssistPanel> {
  bool _apps = false;

  void _close() => Navigator.of(context).pop();

  /// Panel va ustidagi sahifalarni yopib, ilova ichida o'tadi.
  void _goInApp(void Function(NavNotifier nav) go) {
    final nav = ref.read(navProvider.notifier);
    Navigator.of(context).popUntil((r) => r.isFirst);
    go(nav);
  }

  Future<void> _alert(String text) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: Text(text),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text(UiStr.sOk)),
          ],
        ),
      );

  Future<void> _launch(String pkg) async {
    final native = ref.read(nativeChannelProvider);
    _close();
    await native.launchApp(pkg);
  }

  Future<void> _system(String key) async {
    final list = await ref.read(nativeChannelProvider).appList();
    if (!mounted) return;
    if (list.isEmpty) return _alert('Ilovalar ro’yxati olinmadi');
    final installed = list.map((e) => e.pkg).toSet();
    var pkg = _sysPkgs[key]!.where(installed.contains).firstOrNull;
    pkg ??= list.where((e) => _sysNames[key]!.hasMatch(e.name.trim())).firstOrNull?.pkg;
    if (pkg == null) {
      return _alert('${_sysTitles[key]} ilovasi topilmadi. Uni "Ilovalar" bo’limiga qo’lda qo’shing.');
    }
    await _launch(pkg);
  }

  Future<void> _act(String key) async {
    final native = ref.read(nativeChannelProvider);
    switch (key) {
      case 'tq':
      case 'ib':
        _close();
        await native.openSite(key == 'tq' ? _siteTq : _siteIb);
      case 'dl':
        _goInApp((n) => n.openApp(MiniApp.mut));
      case 'nt':
        _goInApp((n) => n.openApp(MiniApp.notes));
      case 'pa':
        setState(() => _apps = true);
      case 'hm':
        final isDefault = await native.homeDefault();
        final opened = !isDefault && await native.openSysLauncher() == 1;
        if (!mounted) return;
        if (opened) {
          _close();
        } else {
          _goInApp((n) => n.showTab(MainTab.home));
        }
      default:
        await _system(key);
    }
  }

  Future<void> _pick() async {
    final all = await ref.read(nativeChannelProvider).appList();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.tokens.bg,
      builder: (_) => _AppPicker(all),
    );
  }

  Widget _tile({
    required String label,
    Widget? icon,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
  }) {
    final t = context.tokens;
    return Material(
      color: t.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: t.bd),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[icon, const SizedBox(height: 5)],
              Text(
                label,
                maxLines: icon == null ? 3 : 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(color: t.ac, fontSize: icon == null ? 13 : 11.5, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ringIcon(IconData data) {
    final t = context.tokens;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: t.bd)),
      child: Icon(data, color: t.ac, size: 22),
    );
  }

  List<Widget> _mainTiles() {
    const items = <(String, String, IconData?)>[
      ('tq', 'Tibbul qulub', null),
      ('ib', 'Ibn Sino Academy', null),
      ('dl', 'Daloilul Xayrot', null),
      ('pa', 'Ilovalar', Icons.grid_view_rounded),
      ('hm', 'Home', Icons.home_outlined),
      ('nt', 'Eslatma', Icons.edit_note_rounded),
      ('ph', 'Telefon', Icons.phone_outlined),
      ('sm', 'SMS', Icons.sms_outlined),
      ('cm', 'Kamera', Icons.photo_camera_outlined),
    ];
    return [
      for (final (key, label, icon) in items)
        _tile(label: label, icon: icon == null ? null : _ringIcon(icon), onTap: () => _act(key)),
    ];
  }

  List<Widget> _appTiles(List<AssistApp> fav) => [
        for (final app in fav)
          _tile(
            label: app.name,
            icon: _PkgIcon(app.pkg, key: ValueKey(app.pkg)),
            onTap: () => _launch(app.pkg),
            onLongPress: () => ref
                .read(assistProvider.notifier)
                .setFav(fav.where((e) => e.pkg != app.pkg).toList()),
          ),
        _tile(label: UiStr.sQoshish, icon: _ringIcon(Icons.add_rounded), onTap: _pick),
      ];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fav = ref.watch(assistProvider.select((s) => s.fav));
    final size = MediaQuery.sizeOf(context);
    final side = [330.0, size.width * 0.9, size.height * 0.72].reduce((a, b) => a < b ? a : b);

    Widget pill(Widget child, VoidCallback onTap) => TextButton(
          style: TextButton.styleFrom(
            backgroundColor: t.card,
            foregroundColor: t.mu,
            side: BorderSide(color: t.bd),
          ),
          onPressed: onTap,
          child: child,
        );

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_apps) ...[
            pill(
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [Icon(Icons.arrow_back_rounded, size: 20), SizedBox(width: 6), Text(UiStr.sIlovalar)],
              ),
              () => setState(() => _apps = false),
            ),
            const SizedBox(height: 10),
          ],
          Material(
            color: t.bg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
              side: BorderSide(color: t.bd),
            ),
            child: SizedBox(
              width: side,
              height: side,
              child: GridView.count(
                crossAxisCount: 3,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                padding: const EdgeInsets.all(14),
                children: _apps ? _appTiles(fav) : _mainTiles(),
              ),
            ),
          ),
          if (!_apps) ...[
            const SizedBox(height: 10),
            pill(const Text(UiStr.sTugmaniYashirish), () {
              ref.read(assistProvider.notifier).setOn(false);
              _close();
            }),
          ],
        ],
      ),
    );
  }
}

class _AppPicker extends ConsumerStatefulWidget {
  final List<AssistApp> all;
  const _AppPicker(this.all);

  @override
  ConsumerState<_AppPicker> createState() => _AppPickerState();
}

class _AppPickerState extends ConsumerState<_AppPicker> {
  String _query = '';

  void _toggle(AssistApp app) {
    final fav = ref.read(assistProvider).fav;
    final has = fav.any((e) => e.pkg == app.pkg);
    ref.read(assistProvider.notifier).setFav(
          has ? fav.where((e) => e.pkg != app.pkg).toList() : [...fav, app],
        );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final selected = ref.watch(assistProvider.select((s) => s.fav)).map((e) => e.pkg).toSet();
    final q = _query.trim().toLowerCase();
    final list = widget.all.where((e) => q.isEmpty || e.name.toLowerCase().contains(q)).toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(14, 14, 14, 14 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(UiStr.sTezkorIlovalarniTanlang,
              style: TextStyle(color: t.tx, fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          TextField(
            decoration: const InputDecoration(hintText: UiStr.sQidirish),
            onChanged: (v) => setState(() => _query = v),
          ),
          Expanded(
            child: list.isEmpty
                ? Center(
                    child: Text(widget.all.isEmpty ? 'Ilova topilmadi' : 'Topilmadi',
                        style: TextStyle(color: t.mu)),
                  )
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final app = list[i];
                      return ListTile(
                        key: ValueKey(app.pkg),
                        leading: _PkgIcon(app.pkg, key: ValueKey(app.pkg)),
                        title: Text(app.name, style: TextStyle(color: t.tx)),
                        trailing: Icon(
                          selected.contains(app.pkg) ? Icons.check_circle_rounded : Icons.circle_outlined,
                          color: selected.contains(app.pkg) ? t.ac : t.mu,
                        ),
                        onTap: () => _toggle(app),
                      );
                    },
                  ),
          ),
          FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text(UiStr.sTayyor)),
        ],
      ),
    );
  }
}
