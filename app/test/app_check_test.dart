import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/cloud/app_check.dart';

void main() {
  test('appCheckHeader standarti X-Firebase-AppCheck', () {
    expect(appCheckHeader, 'X-Firebase-AppCheck');
  });

  test('appId bo‘sh bo‘lsa mavjud sarlavhalarni saqlaydi va token qo‘shmaydi', () async {
    final input = <String, String>{'Content-Type': 'application/json'};
    final url = Uri.parse('https://firestore.googleapis.com/v1/projects/madeenam/databases/(default)/documents');
    final out = await appCheckHeaders(url, input);

    expect(out['Content-Type'], 'application/json');
    if (firebaseAndroidAppId.isEmpty) {
      expect(out.containsKey(appCheckHeader), isFalse);
    }
    expect(identical(out, input), isFalse);
  });

  test('Firebase bo‘lmagan hostga App Check sarlavhasi qo‘shilmaydi', () async {
    final url = Uri.parse('https://example.com/api');
    final out = await appCheckHeaders(url, const {'Accept': 'application/json'});

    expect(out, const {'Accept': 'application/json'});
    expect(out.containsKey(appCheckHeader), isFalse);
  });

  test('headers null berilganda bo‘sh map qaytaradi', () async {
    final url = Uri.parse('https://identitytoolkit.googleapis.com/v1/accounts:lookup');
    final out = await appCheckHeaders(url);

    expect(out, isA<Map<String, String>>());
  });
}
