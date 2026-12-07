import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/widgets/modal_sheet.dart';

/// "Alloh bor" va Minimalist cheklovlar sozlamalari (`NativeApi` sx*/al*/ast*/blk* metodlari).
class BlockerSettingsScreen extends ConsumerStatefulWidget {
  const BlockerSettingsScreen({super.key});

  @override
  ConsumerState<BlockerSettingsScreen> createState() => _BlockerSettingsScreenState();
}

class _BlockerSettingsScreenState extends ConsumerState<BlockerSettingsScreen> {
  bool _a11y = false;
  bool _nfEnabled = false;
  int _nfCount = 0;
  bool _askOn = true;
  bool _shortsOff = false;
  bool _sitesOff = false;
  bool _astOn = true;
  List<String> _words = [];
  final _wordCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final native = ref.read(nativeChannelProvider);
    final a11y = await native.a11yOn();
    final sxSt = jsonDecode(await native.sxState()) as Map<String, dynamic>;
    final sxCfg = jsonDecode(await native.sxCfgGet()) as Map<String, dynamic>;
    final al = jsonDecode(await native.alGet()) as Map<String, dynamic>;
    final ast = jsonDecode(await native.astGet()) as Map<String, dynamic>;
    if (!mounted) return;
    setState(() {
      _a11y = a11y;
      _nfEnabled = sxSt['nf'] == true;
      _nfCount = (sxSt['nfCount'] as num?)?.toInt() ?? 0;
      _askOn = sxCfg['ask'] != 0;
      _shortsOff = sxCfg['shorts'] == 1;
      _sitesOff = sxCfg['sites'] == 1;
      _astOn = ast['on'] != false;
      _words = ((al['words'] as List?) ?? []).map((e) => e.toString()).toList();
    });
  }

  Future<void> _saveSxCfg() async {
    final native = ref.read(nativeChannelProvider);
    final raw = await native.sxCfgGet();
    final cfg = (jsonDecode(raw) as Map<String, dynamic>);
    cfg['ask'] = _askOn ? 1 : 0;
    cfg['shorts'] = _shortsOff ? 1 : 0;
    cfg['sites'] = _sitesOff ? 1 : 0;
    await native.sxCfgSet(jsonEncode(cfg));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final native = ref.read(nativeChannelProvider);

    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: t.bg,
        foregroundColor: t.tx,
        title: const Text('Himoya va cheklovlar', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          Container(
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: t.bd),
            ),
            child: Column(
              children: [
                ListTile(
                  title: Text('Maxsus imkoniyatlar (Accessibility)', style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                  subtitle: Text(_a11y ? 'Yoqilgan' : 'O’chiq — yoqish uchun bosing', style: TextStyle(color: _a11y ? t.ac : t.rd)),
                  trailing: Icon(Icons.open_in_new_rounded, color: t.ac),
                  onTap: () => native.blkOpenA11y(),
                ),
                Divider(height: 1, color: t.bd),
                SwitchListTile(
                  title: Text('Ilova ochishdan oldin so’rash', style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                  value: _askOn,
                  activeColor: t.ac,
                  onChanged: (v) async {
                    setState(() => _askOn = v);
                    await _saveSxCfg();
                  },
                ),
                SwitchListTile(
                  title: Text('Qisqa videolarni (Reels/Shorts/TikTok) bloklash', style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                  value: _shortsOff,
                  activeColor: t.ac,
                  onChanged: (v) async {
                    setState(() => _shortsOff = v);
                    await _saveSxCfg();
                  },
                ),
                SwitchListTile(
                  title: Text('Saytlarni bloklash', style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                  value: _sitesOff,
                  activeColor: t.ac,
                  onChanged: (v) async {
                    setState(() => _sitesOff = v);
                    await _saveSxCfg();
                  },
                ),
                SwitchListTile(
                  title: Text('Suzuvchi yordamchi tugma', style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                  value: _astOn,
                  activeColor: t.ac,
                  onChanged: (v) async {
                    setState(() => _astOn = v);
                    await native.astSet(jsonEncode({'on': v}));
                  },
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
                Text('So’z filtri (Alloh bor)', style: TextStyle(color: t.tx, fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _wordCtrl,
                        decoration: const InputDecoration(hintText: 'Yangi so’z…'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: t.ac, foregroundColor: t.onAc),
                      onPressed: () async {
                        final w = _wordCtrl.text.trim();
                        if (w.isEmpty) return;
                        final next = [..._words, w];
                        await native.alWords(jsonEncode(next));
                        _wordCtrl.clear();
                        await _load();
                      },
                      child: const Text('Qo’shish'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _words.map((w) => Chip(label: Text(w))).toList(),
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
            child: Column(
              children: [
                ListTile(
                  title: Text('Bildirishnoma filtri', style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                  subtitle: Text('${_nfEnabled ? 'Yoqilgan' : 'O’chiq'} · $_nfCount ta yozuv', style: TextStyle(color: t.mu)),
                  trailing: TextButton(
                    onPressed: () => native.nfOpenSettings(),
                    child: const Text('Sozlash'),
                  ),
                ),
                ListTile(
                  title: Text('Bildirishnoma jurnalini tozalash', style: TextStyle(color: t.rd)),
                  onTap: () async {
                    await native.nfClear();
                    await _load();
                    if (mounted) showAppToast(context, 'Jurnal tozalandi');
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
