import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/app_log.dart';
import 'content_service.dart';

class DaloilScreen extends ConsumerStatefulWidget {
  const DaloilScreen({super.key});

  @override
  ConsumerState<DaloilScreen> createState() => _DaloilScreenState();
}

class _DaloilScreenState extends ConsumerState<DaloilScreen> {
  List<DaloilSection> _sections = const [];
  int _selectedIdx = 0;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final svc = ref.read(contentServiceProvider);
    _sections = svc.getCachedDaloil();
    unawaited(_sync());
  }

  Future<void> _sync({bool force = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref.read(contentServiceProvider).syncDaloil(force: force);
      if (!mounted) return;
      setState(() {
        _sections = list;
        if (_selectedIdx >= _sections.length) _selectedIdx = 0;
        _loading = false;
      });
    } catch (e, st) {
      AppLog.error(e, st, 'daloil_screen');
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_sections.isEmpty) {
          _error = 'Ma’lumotni yuklab bo‘lmadi. Internetni tekshirib qayta urining.';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    if (_sections.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_loading) ...[
                CircularProgressIndicator(color: t.ac),
                const SizedBox(height: 16),
                Text('Yuklanmoqda…', style: TextStyle(color: t.mu, fontSize: 15)),
              ] else ...[
                Icon(Icons.menu_book_outlined, size: 44, color: t.mu),
                const SizedBox(height: 12),
                Text(
                  _error ?? 'Hozircha Daloil bo‘limlari e’lon qilinmagan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.tx, fontSize: 15, height: 1.4),
                ),
                const SizedBox(height: 16),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: t.ac, foregroundColor: t.onAc),
                    onPressed: () => _sync(force: true),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Qayta urinish'),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final current = _sections[_selectedIdx.clamp(0, _sections.length - 1)];

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: List.generate(_sections.length, (i) {
              final sel = _selectedIdx == i;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(_sections[i].title),
                  selected: sel,
                  selectedColor: t.ac,
                  labelStyle: TextStyle(color: sel ? t.onAc : t.tx, fontWeight: FontWeight.w700),
                  onSelected: (_) => setState(() => _selectedIdx = i),
                ),
              );
            }),
          ),
        ),
        if (_loading)
          LinearProgressIndicator(minHeight: 2, color: t.ac, backgroundColor: t.bd),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: t.card,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: t.bd),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      current.title,
                      style: TextStyle(color: t.ac, fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    if (current.arabic.trim().isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text(
                        current.arabic,
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: 'AmiriQuran',
                          color: t.tx,
                          fontSize: 22,
                          height: 1.9,
                        ),
                      ),
                    ],
                    if (current.translation.trim().isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Divider(color: t.bd),
                      const SizedBox(height: 10),
                      Text(
                        current.translation,
                        style: TextStyle(color: t.tx, fontSize: 15.5, height: 1.65),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
