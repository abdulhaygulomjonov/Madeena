import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/widgets/modal_sheet.dart';

class InstalledApp {
  final String name;
  final String pkg;
  const InstalledApp({required this.name, required this.pkg});
}

/// Minimalist Launcher (HOME) rejimi (`block-05.js` `hmO`):
/// 6 ustunli ilovalar panjarasi, qidiruv, yorliqlar, tizim launcheriga o'tish, qulflash va fon rasmi.
class LauncherScreen extends ConsumerStatefulWidget {
  const LauncherScreen({super.key});

  @override
  ConsumerState<LauncherScreen> createState() => _LauncherScreenState();
}

class _LauncherScreenState extends ConsumerState<LauncherScreen> {
  List<InstalledApp> _apps = [];
  String _query = '';
  bool _isDefault = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final native = ref.read(nativeChannelProvider);
    final def = await native.homeDefault();
    final raw = await native.blkApps();
    final list = (jsonDecode(raw) as List)
        .map((e) => InstalledApp(
              name: (e as Map)['n']?.toString() ?? '',
              pkg: e['p']?.toString() ?? '',
            ))
        .where((a) => a.pkg.isNotEmpty)
        .toList();
    if (!mounted) return;
    setState(() {
      _isDefault = def;
      _apps = list;
      _loading = false;
    });
  }

  void _openAppMenu(InstalledApp app) async {
    final native = ref.read(nativeChannelProvider);
    final scRaw = await native.shortcuts(app.pkg);
    final scList = (jsonDecode(scRaw) as List).cast<Map<String, dynamic>>();
    if (!mounted) return;

    showAppModal(
      context: context,
      title: app.name,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ...scList.map(
            (s) => ListTile(
              leading: const Icon(Icons.shortcut_rounded),
              title: Text(s['n']?.toString() ?? ''),
              onTap: () {
                Navigator.of(context).pop();
                native.startShortcut(app.pkg, s['id']?.toString() ?? '');
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline_rounded),
            title: const Text('Ilova haqida'),
            onTap: () {
              Navigator.of(context).pop();
              native.appInfo(app.pkg);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final native = ref.read(nativeChannelProvider);
    final filtered = _apps
        .where((a) => _query.isEmpty || a.name.toLowerCase().contains(_query))
        .toList();

    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: t.bg,
        foregroundColor: t.tx,
        title: const Text('Hamma ilovalar', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Tizim launcheri',
            onPressed: () => native.openSysLauncher(),
            icon: const Icon(Icons.launch_rounded),
          ),
          IconButton(
            tooltip: 'Oxirgi ilovalar',
            onPressed: () => native.recents(),
            icon: const Icon(Icons.view_carousel_outlined),
          ),
          IconButton(
            tooltip: 'Ekranni qulflash',
            onPressed: () => native.lockScreen(),
            icon: const Icon(Icons.lock_outline_rounded),
          ),
        ],
      ),
      body: GestureDetector(
        onDoubleTap: () => native.lockScreen(),
        child: Column(
          children: [
            if (!_isDefault)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: t.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: t.bd),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Madeena asosiy ekran (Launcher) qilib tanlanmagan',
                        style: TextStyle(color: t.mu, fontSize: 12.5),
                      ),
                    ),
                    TextButton(
                      onPressed: () => native.homeSet(),
                      child: Text('O’rnatish', style: TextStyle(color: t.ac, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                style: TextStyle(color: t.tx),
                decoration: InputDecoration(
                  hintText: 'Ilova qidirish…',
                  hintStyle: TextStyle(color: t.mu),
                  filled: true,
                  fillColor: t.card,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: t.bd),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? Center(child: CircularProgressIndicator(color: t.ac))
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 6,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 6,
                        childAspectRatio: 0.72,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (_, idx) {
                        final app = filtered[idx];
                        return GestureDetector(
                          onTap: () => native.launchApp(app.pkg),
                          onLongPress: () => _openAppMenu(app),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: t.card,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: t.bd),
                                ),
                                child: Icon(Icons.apps_rounded, color: t.ac, size: 22),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                app.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: t.tx, fontSize: 10.5, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
