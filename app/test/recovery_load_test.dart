import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/storage/original_import.dart';

Map<String, dynamic> _env(String name) => {
      'data': {
        'tb': {
          'tables': [
            {'id': 1, 'n': name, 'cols': [], 'rows': []},
          ],
        },
      },
    };

String _name(Map<String, dynamic>? env) => env!['data']['tb']['tables'][0]['n'] as String;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late File work;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('madeena_recovery_');
    work = File('${dir.path}/orig/work/current.json');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => dir.path,
    );
  });

  tearDown(() => dir.deleteSync(recursive: true));

  test('yangi o‘rnatish: null, tiklash emas', () async {
    expect(await loadBackup(), isNull);
  });

  test('buzilgan current.json: .bak ochiladi va belgilanadi', () async {
    await saveWork(_env('eski'));
    await saveWork(_env('yangi'));
    work.writeAsStringSync('{"da');
    final loaded = await loadBackup();
    expect(_name(loaded), 'eski');
    expect(loaded![kRecoveredMark], isTrue);
  });

  test('hamma nusxa buzilgan: bo‘sh holat emas, xato', () async {
    work.createSync(recursive: true);
    work.writeAsStringSync('{"da');
    await expectLater(loadBackup(), throwsFormatException);
  });

  test('import eski .bak bilan almashib qolmaydi', () async {
    await saveWork(_env('eski'));
    await saveWork(_env('yangi'));
    await importBackup(Uint8List.fromList(utf8.encode(jsonEncode(_env('import')))));
    final loaded = await loadBackup();
    expect(_name(loaded), 'import');
    expect(loaded!.containsKey(kRecoveredMark), isFalse);
  });
}
