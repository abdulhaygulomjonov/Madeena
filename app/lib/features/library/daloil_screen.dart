import 'package:flutter/material.dart';
import '../../app/theme/app_tokens.dart';

class DaloilScreen extends StatefulWidget {
  const DaloilScreen({super.key});

  @override
  State<DaloilScreen> createState() => _DaloilScreenState();
}

class _DaloilScreenState extends State<DaloilScreen> {
  int _selectedIdx = 0;

  static const _sections = [
    ('Kirish', 'Allohumma solli ‘alaa Sayyidinaa Muhammadin va ‘alaa aali Sayyidinaa Muhammad.'),
    ('1. Dushanba', 'Dushanba kuni o’qiladigan salovatlar hizbi.'),
    ('2. Seshanba', 'Seshanba kuni o’qiladigan salovatlar hizbi.'),
    ('3. Chorshanba', 'Chorshanba kuni o’qiladigan salovatlar hizbi.'),
    ('4. Payshanba', 'Payshanba kuni o’qiladigan salovatlar hizbi.'),
    ('5. Juma', 'Juma kuni o’qiladigan salovatlar hizbi.'),
    ('6. Shanba', 'Shanba kuni o’qiladigan salovatlar hizbi.'),
    ('7. Yakshanba', 'Yakshanba kuni o’qiladigan salovatlar hizbi.'),
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final current = _sections[_selectedIdx];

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
                  label: Text(_sections[i].$1),
                  selected: sel,
                  selectedColor: t.ac,
                  labelStyle: TextStyle(color: sel ? t.onAc : t.tx, fontWeight: FontWeight.w700),
                  onSelected: (_) => setState(() => _selectedIdx = i),
                ),
              );
            }),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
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
                      current.$1,
                      style: TextStyle(color: t.ac, fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      current.$2,
                      style: TextStyle(color: t.tx, fontSize: 16, height: 1.7),
                    ),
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
