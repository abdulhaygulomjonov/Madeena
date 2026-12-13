import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/l10n/strings_ui.dart';
import '../../app/theme/app_tokens.dart';
import 'push_service.dart';

/// Push xabarlarga alohida rozilik.
class PushTile extends ConsumerStatefulWidget {
  const PushTile({super.key});
  @override
  ConsumerState<PushTile> createState() => _PushTileState();
}

class _PushTileState extends ConsumerState<PushTile> {
  bool _on = false;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final s = await ref.read(pushServiceProvider).state();
    if (mounted) setState(() {
      _on = s.on;
      _busy = false;
    });
  }

  Future<bool> _consent() async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text(UiStr.sPushSarlavha),
          content: const Text(UiStr.sPushRozilik),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text(UiStr.sBekor)),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text(UiStr.sPushRoziman)),
          ],
        ),
      ) ==
      true;

  Future<void> _change(bool v) async {
    final svc = ref.read(pushServiceProvider);
    final messenger = ScaffoldMessenger.of(context);
    if (v && !await _consent()) return;
    if (!mounted) return;
    setState(() => _busy = true);
    var res = PushResult.ok;
    if (v) {
      res = await svc.enable();
    } else {
      await svc.disable();
    }
    final error = switch (res) {
      PushResult.ok => null,
      PushResult.denied => UiStr.sPushRuxsatYoq,
      PushResult.unavailable => UiStr.sPushMavjudEmas,
      PushResult.failed => UiStr.sPushXato,
    };
    if (error != null) messenger.showSnackBar(SnackBar(content: Text(error)));
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: t.card,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22), side: BorderSide(color: t.bd)),
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        title: Text(UiStr.sPushSarlavha, style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
        subtitle: Text(UiStr.sPushIzoh, style: TextStyle(color: t.mu, fontSize: 12.5)),
        value: _on,
        activeColor: t.ac,
        onChanged: _busy ? null : _change,
      ),
    );
  }
}
