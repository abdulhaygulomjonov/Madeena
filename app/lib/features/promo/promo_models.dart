/// Matches `window.ML_FB` in `index.html` and `promo.js` verbatim.
class FirebasePromoConfig {
  static const String apiKey = String.fromEnvironment(
    'ML_FB_API_KEY',
    defaultValue: 'AIzaSyBZjCn9s7IaGr6dUew0GzaZXUHGaxGZ3P4',
  );
  static const String projectId = String.fromEnvironment(
    'ML_FB_PROJECT_ID',
    defaultValue: 'madeenam',
  );
}

class PromoReward {
  final int stars;
  final List<String> items;
  final String msg;
  const PromoReward({this.stars = 0, this.items = const [], this.msg = ''});

  String describe() {
    final parts = <String>[];
    if (stars > 0) parts.add('★ $stars yulduz');
    if (items.isNotEmpty) parts.add(items.join(', '));
    return parts.isEmpty ? '—' : parts.join(' + ');
  }
}

class PromoDoc {
  final String id;
  final bool active;
  final int uses;
  final int? maxUses;
  final DateTime? expiresAt;
  final String? onlyEmail;
  final PromoReward reward;

  const PromoDoc({
    required this.id,
    required this.active,
    required this.uses,
    this.maxUses,
    this.expiresAt,
    this.onlyEmail,
    required this.reward,
  });
}

class FirestoreApiException implements Exception {
  final String message;
  final int status;
  const FirestoreApiException(this.message, this.status);
  @override
  String toString() => message;
}
