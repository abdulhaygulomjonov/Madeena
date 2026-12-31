import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/core/user_error.dart';

void main() {
  test('tarmoq va format xatolari', () {
    expect(userError(TimeoutException('t')), UiStr.errNet);
    expect(userError(const FormatException('Tushunarli matn')), 'Tushunarli matn');
    expect(userError(const FormatException('bad', '{')), UiStr.errFormat);
  });

  test('HTTP kodlari', () {
    expect(userError(Exception('Xato 401')), UiStr.errAuth);
    expect(userError(Exception('Xato 403')), UiStr.errDenied);
    expect(userError(Exception('Xato 503')), UiStr.errServer);
  });

  test('texnik matn yashiriladi, oddiy matn qoladi', () {
    expect(userError(Exception('PERMISSION_DENIED')), UiStr.errUnknown);
    expect(userError(StateError('x')), UiStr.errUnknown);
    expect(userError(Exception('Bunday kod topilmadi')), 'Bunday kod topilmadi');
  });
}
