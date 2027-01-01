import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';
import 'package:madeena_app/features/library/daloil_screen.dart';

import 'helpers/test_env.dart';

Future<void> _open(WidgetTester tester, http.Client client, Map<String, Object> initial) async {
  usePhoneView(tester);
  final (sp, _) = await mockPrefs(initial);
  await http.runWithClient(() async {
    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(sp)],
      child: const MaterialApp(home: Scaffold(body: DaloilScreen())),
    ));
    await tester.pumpAndSettle();
  }, () => client);
}

void main() {
  final offline = MockClient((_) async => http.Response('', 500));

  testWidgets('keshsiz va aloqasiz: xabar va qayta urinish tugmasi', (tester) async {
    await _open(tester, offline, const {});
    expect(find.textContaining('yuklab bo‘lmadi'), findsOneWidget);
    expect(find.text('Qayta urinish'), findsOneWidget);
  });

  testWidgets('aloqasiz ham kesh ko\'rinadi va bo\'lim almashadi', (tester) async {
    await _open(tester, offline, {
      'g-daloil-cache': jsonEncode([
        {'id': 'a', 'title': 'Birinchi', 'translation': 'matn bir', 'order': 1, 'published': true},
        {'id': 'b', 'title': 'Ikkinchi', 'translation': 'matn ikki', 'order': 2, 'published': true},
      ]),
    });
    expect(find.text('matn bir'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Ikkinchi'));
    await tester.pumpAndSettle();
    expect(find.text('matn ikki'), findsOneWidget);
    expect(find.text('matn bir'), findsNothing);
  });
}
