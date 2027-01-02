import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android xavfsizlik XML fayllari to‘g‘ri sozlangan', () {
    final nsc = File('android/app/src/main/res/xml/network_security_config.xml').readAsStringSync();
    expect(nsc.contains('cleartextTrafficPermitted="false"'), isTrue);

    final backup = File('android/app/src/main/res/xml/backup_rules.xml').readAsStringSync();
    expect(backup.contains('gauth.xml'), isTrue);

    final extract = File('android/app/src/main/res/xml/data_extraction_rules.xml').readAsStringSync();
    expect(extract.contains('gauth.xml'), isTrue);

    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest.contains('usesCleartextTraffic="false"'), isTrue);
  });
}
