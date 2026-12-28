import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/features/notes/notes_screen.dart';

import 'helpers/test_env.dart';

String _notes(List<Map<String, dynamic>> items) => jsonEncode({'v': 3, 'items': items});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpNotes(WidgetTester tester, {String? raw}) async {
    usePhoneView(tester);
    final (sp, prefs) = await mockPrefs();
    final store = memStore(prefs, ls: {if (raw != null) 'notes-v1': raw});
    await tester.pumpWidget(harness(sp: sp, store: store, child: const NotesScreen()));
    await tester.pumpAndSettle();
  }

  final sample = _notes([
    {'id': 'n1', 't': 'Bozor', 'x': 'Non va sut'},
    {'id': 'n2', 't': 'Dars', 'x': 'Flutter test yozish'},
  ]);

  test('NoteEntry: teglar standart bo‘sh', () {
    const n = NoteEntry(id: '1', title: 'a', body: 'b');
    expect(n.tags, isEmpty);
  });

  testWidgets('eslatmalar bo‘sh bo‘lsa yo‘l-yo‘riq matni ko‘rinadi', (tester) async {
    await pumpNotes(tester);
    expect(find.text(UiStr.sHaliEslatmaYoqNyangisini), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('saqlangan eslatmalar sarlavha va matn bilan chiqadi', (tester) async {
    await pumpNotes(tester, raw: sample);
    expect(find.byType(ListTile), findsNWidgets(2));
    expect(find.text('Bozor'), findsOneWidget);
    expect(find.text('Non va sut'), findsOneWidget);
    expect(find.text('Dars'), findsOneWidget);
  });

  testWidgets('qidiruv sarlavha bo‘yicha, katta-kichik harfga bog‘liq emas', (tester) async {
    await pumpNotes(tester, raw: sample);
    await tester.enterText(find.byType(TextField), 'BOZ');
    await tester.pump();
    expect(find.text('Bozor'), findsOneWidget);
    expect(find.text('Dars'), findsNothing);
  });

  testWidgets('qidiruv matn ichidan ham topadi', (tester) async {
    await pumpNotes(tester, raw: sample);
    await tester.enterText(find.byType(TextField), 'flutter');
    await tester.pump();
    expect(find.text('Dars'), findsOneWidget);
    expect(find.text('Bozor'), findsNothing);
  });

  testWidgets('hech narsa topilmasa bo‘sh holat matni chiqadi, qidiruv tozalansa qaytadi', (tester) async {
    await pumpNotes(tester, raw: sample);
    await tester.enterText(find.byType(TextField), 'yo‘qqqq');
    await tester.pump();
    expect(find.byType(ListTile), findsNothing);
    expect(find.text(UiStr.sHaliEslatmaYoqNyangisini), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(find.byType(ListTile), findsNWidgets(2));
  });

  testWidgets('buzilgan JSON ilovani yiqitmaydi, bo‘sh ro‘yxat ko‘rsatiladi', (tester) async {
    await pumpNotes(tester, raw: '{buzuq json');
    expect(find.byType(ListTile), findsNothing);
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('yaroqsiz yozuvlar o‘tkazib yuboriladi', (tester) async {
    await pumpNotes(tester, raw: jsonEncode({'v': 3, 'items': ['x', 7, {'id': 'n9', 't': 'Yaroqli', 'x': ''}]}));
    expect(find.byType(ListTile), findsOneWidget);
    expect(find.text('Yaroqli'), findsOneWidget);
  });

  testWidgets('qo‘shish tugmasi tahrirlash oynasini ochadi (sarlavha maydoni va Saqlash)', (tester) async {
    await pumpNotes(tester, raw: sample);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump();
    expect(find.text(UiStr.sSarlavha), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
  });
}
