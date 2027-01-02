import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/features/promo/promo_models.dart';

void main() {
  group('PromoReward.describe', () {
    test('handles empty, stars-only, items-only, and combined rewards', () {
      expect(const PromoReward().describe(), '—');
      expect(const PromoReward(stars: 10).describe(), '★ 10 yulduz');
      expect(const PromoReward(items: ['hat']).describe(), 'hat');
      expect(
        const PromoReward(stars: 5, items: ['hat', 'robe']).describe(),
        '★ 5 yulduz + hat, robe',
      );
    });
  });

  group('FirestoreApiException', () {
    test('preserves message and HTTP status code', () {
      const err = FirestoreApiException('Permission denied', 403);
      expect(err.status, 403);
      expect(err.toString(), 'Permission denied');
    });
  });
}
