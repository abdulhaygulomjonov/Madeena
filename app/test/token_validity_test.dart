import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/cloud/token_validity.dart';

void main() {
  test('isAuthTokenValid null, bo‘sh va muddati o‘tgan tokenni rad etadi', () {
    final now = DateTime(2027, 1, 2, 12, 0);
    expect(isAuthTokenValid(null, now.add(const Duration(hours: 1)), now: now), isFalse);
    expect(isAuthTokenValid('', now.add(const Duration(hours: 1)), now: now), isFalse);
    expect(isAuthTokenValid('abc', null, now: now), isFalse);
    expect(isAuthTokenValid('abc', now.add(const Duration(seconds: 30)), now: now), isFalse);
    expect(isAuthTokenValid('abc', now.add(const Duration(minutes: 5)), now: now), isTrue);
  });
}
