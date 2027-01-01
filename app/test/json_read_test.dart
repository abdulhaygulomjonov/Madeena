import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/utils/json_read.dart';

void main() {
  test("to'g'ri tur o'z holicha qaytadi", () {
    expect(asString('a'), 'a');
    expect(asNum(2.5), 2.5);
    expect(asBool(false), false);
    expect(asList([1]), [1]);
  });

  test("noto'g'ri tur xato bermaydi, null qaytadi", () {
    expect(asString(1), isNull);
    expect(asNum('1'), isNull);
    expect(asBool('true'), isNull);
    expect(asList(<String, int>{}), isNull);
  });
}
