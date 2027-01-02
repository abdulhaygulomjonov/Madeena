import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/cloud/json_read.dart';

void main() {
  group('JsonRead', () {
    test('decodeMapOrNull handles valid, invalid, and non-map JSON', () {
      expect(JsonRead.decodeMapOrNull('{"a":1}'), {'a': 1});
      expect(JsonRead.decodeMapOrNull('[1,2]'), isNull);
      expect(JsonRead.decodeMapOrNull('not-json'), isNull);
      expect(JsonRead.decodeMapOrNull(''), isNull);
      expect(JsonRead.decodeMapOrNull(null), isNull);
    });

    test('decodeListOrEmpty handles valid, invalid, and non-list JSON', () {
      expect(JsonRead.decodeListOrEmpty('[1,"b"]'), [1, 'b']);
      expect(JsonRead.decodeListOrEmpty('{"a":1}'), isEmpty);
      expect(JsonRead.decodeListOrEmpty('{bad'), isEmpty);
      expect(JsonRead.decodeListOrEmpty(null), isEmpty);
    });
  });
}
