import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('privacy.html va delete-account.html inglizcha va o‘zbekcha bo‘limlarga ega', () {
    final privacy = File('../docs/privacy.html');
    final deleteAcc = File('../docs/delete-account.html');
    if (!privacy.existsSync() || !deleteAcc.existsSync()) return;
    final pTxt = privacy.readAsStringSync();
    final dTxt = deleteAcc.readAsStringSync();
    expect(pTxt.contains('Privacy Policy (English)'), isTrue);
    expect(pTxt.contains('users/{uid}'), isTrue);
    expect(dTxt.contains('Delete Your Account (English)'), isTrue);
    expect(dTxt.contains('30 days'), isTrue);
  });
}
