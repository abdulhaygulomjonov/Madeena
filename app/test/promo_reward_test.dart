import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/features/promo/promo_service.dart';

void main() {
  test('bo\'sh mukofot chiziqcha bilan ko\'rsatiladi', () {
    expect(const PromoReward().describe(), '—');
  });

  test('yulduz va narsalar birga ko\'rsatiladi', () {
    expect(const PromoReward(stars: 5, items: ['a', 'b']).describe(), '★ 5 yulduz + a, b');
  });

  test('faqat narsalar', () {
    expect(const PromoReward(items: ['a']).describe(), 'a');
  });
}
