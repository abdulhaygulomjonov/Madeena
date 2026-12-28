import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/storage/original_import.dart';

Uint8List _bytes(Object o) => Uint8List.fromList(utf8.encode(jsonEncode(o)));

void main() {
  test('parseBackup yaroqli zaxirani qabul qiladi', () {
    final env = parseBackup(_bytes({'data': {'tb': {'tables': []}}}));
    expect(env['data'], isA<Map>());
  });

  test('parseBackup buzilgan yoki begona faylni rad etadi', () {
    expect(() => parseBackup(_bytes([1, 2])), throwsFormatException);
    expect(() => parseBackup(_bytes({'data': {}})), throwsFormatException);
    expect(() => parseBackup(Uint8List.fromList(utf8.encode('{"da'))), throwsFormatException);
  });

  test('preserveCopy nusxa oladi va birinchi nusxani bosmaydi', () async {
    final dir = await Directory.systemTemp.createTemp('madeena');
    addTearDown(() => dir.delete(recursive: true));
    final f = File('${dir.path}/current.json')..writeAsStringSync('asl');
    await preserveCopy(f);
    f.writeAsStringSync('yangi');
    await preserveCopy(f);
    final copies = dir.listSync().whereType<File>().where((x) => x.path.contains('.rescue-')).toList();
    expect(copies, hasLength(1));
    expect(copies.single.readAsStringSync(), 'asl');
  });
}
