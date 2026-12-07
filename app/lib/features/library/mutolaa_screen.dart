import 'package:flutter/material.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';

class MutolaaScreen extends StatefulWidget {
  const MutolaaScreen({super.key});

  @override
  State<MutolaaScreen> createState() => _MutolaaScreenState();
}

class _MutolaaScreenState extends State<MutolaaScreen> {
  String _query = '';
  int? _openIdx;

  static const _topics = [
    '1. Iymon va tavhid',
    '2. Ibodat va ixlos',
    '3. Qalb pokligi',
    '4. Ilm olish fazilati',
    '5. Shafoat',
    '6. Qur’oni karim odoblari',
    '7. Shahidlik martabasi',
    '8. Hashr 22–24 oyatlar',
    '9. A’rof 146 oyat',
    '10. Takosur 1–8 oyatlar',
    '11. Halokat sabablari',
    '12. Qanday bo’lish kerak?',
    '13. Nafs tarbiyasi',
    '14. Vaqt qadri',
    '15. Davomli amal fazilati',
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    if (_openIdx != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _openIdx = null),
                icon: Icon(Icons.arrow_back_rounded, color: t.ac),
                label: Text('Mavzular', style: TextStyle(color: t.ac, fontWeight: FontWeight.w700)),
              ),
            ),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: t.card,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: t.bd),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _topics[_openIdx!],
                        style: TextStyle(color: t.ac, fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Bu bo’limda ${_topics[_openIdx!]} mavzusi bo’yicha mutolaa matni joylashgan.',
                        style: TextStyle(color: t.tx, fontSize: 15.5, height: 1.6),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final filtered = _topics
        .asMap()
        .entries
        .where((e) => _query.isEmpty || e.value.toLowerCase().contains(_query))
        .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            style: TextStyle(color: t.tx),
            decoration: InputDecoration(
              hintText: StringsUz.search,
              hintStyle: TextStyle(color: t.mu),
              filled: true,
              fillColor: t.card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(color: t.bd),
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: filtered.length,
            itemBuilder: (_, idx) {
              final entry = filtered[idx];
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: t.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: t.bd),
                ),
                child: ListTile(
                  onTap: () => setState(() => _openIdx = entry.key),
                  title: Text(entry.value, style: TextStyle(color: t.tx, fontWeight: FontWeight.w700)),
                  trailing: Icon(Icons.chevron_right_rounded, color: t.mu),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
