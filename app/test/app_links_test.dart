import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/constants/app_links.dart';

void main() {
  test('AppLinks barcha havolalari HTTPS', () {
    for (final url in const [
      AppLinks.privacyPolicy,
      AppLinks.deleteAccount,
      AppLinks.tibbulQulub,
      AppLinks.ibnSinaAcademy,
      AppLinks.telegramMedcoders,
    ]) {
      final uri = Uri.parse(url);
      expect(uri.scheme, 'https', reason: 'HTTPS emas: $url');
      expect(uri.host.isNotEmpty, isTrue, reason: 'Host bo‘sh: $url');
    }
  });
}
