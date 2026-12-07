import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/widgets/modal_sheet.dart';

class VaultScreen extends ConsumerStatefulWidget {
  const VaultScreen({super.key});

  @override
  ConsumerState<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends ConsumerState<VaultScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final native = ref.read(nativeChannelProvider);
    final raw = await native.vaultList();
    final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    final detailed = <Map<String, dynamic>>[];
    for (final it in list) {
      final id = it['id'].toString();
      final metaRaw = await native.vaultMeta(id);
      Map<String, dynamic> meta = {};
      try {
        if (metaRaw.isNotEmpty) meta = jsonDecode(metaRaw) as Map<String, dynamic>;
      } catch (_) {}
      detailed.add({'id': id, ...meta});
    }
    if (!mounted) return;
    setState(() {
      _items = detailed;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: t.ac));
    }
    if (_items.isEmpty) {
      return Center(
        child: Text('Yashirin ombor bo’sh', style: TextStyle(color: t.mu, fontSize: 15)),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      itemCount: _items.length,
      itemBuilder: (_, idx) {
        final it = _items[idx];
        final id = it['id'].toString();
        final name = it['name']?.toString() ?? 'Fayl #$id';
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: t.bd),
          ),
          child: ListTile(
            title: Text(name, style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
            subtitle: Text(it['type']?.toString() ?? '', style: TextStyle(color: t.mu, fontSize: 12)),
            trailing: IconButton(
              icon: Icon(Icons.delete_outline, color: t.rd),
              onPressed: () async {
                final ok = await ref.read(nativeChannelProvider).vaultDel(id);
                if (ok && mounted) {
                  showAppToast(context, 'O’chirildi');
                  await _load();
                }
              },
            ),
          ),
        );
      },
    );
  }
}
