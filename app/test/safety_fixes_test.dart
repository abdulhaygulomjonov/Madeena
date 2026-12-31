import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:madeena_app/core/cloud/firestore_sync_client.dart';

import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UnifiedStore: yuklanmagan holat', () {
    test('yozish jimgina yo‘qolmaydi, xato beradi', () async {
      final (_, prefs) = await mockPrefs();
      final store = memStore(prefs);
      expect(store.isLoaded, isFalse);
      expect(store.data['tasks'], isEmpty);
      expect(() => store.data['tasks'] = [1], throwsUnsupportedError);
      expect(() => store.ls['k'] = 'v', throwsUnsupportedError);
      expect(store.isLoaded, isFalse);
    });

    test('yuklangandan keyin yozish mumkin', () async {
      final (_, prefs) = await mockPrefs();
      final store = memStore(prefs);
      await store.ensureLoaded();
      store.data['tasks'] = [1];
      expect(store.data['tasks'], [1]);
    });
  });

  group('akkaunt ma’lumotini o‘chirish: ildiz hujjat', () {
    FirestoreSyncClient client(int status) => FirestoreSyncClient(
          projectId: 'p',
          client: MockClient((_) async => http.Response('', status)),
        );

    test('server rad etsa xato qaytadi', () {
      expect(client(403).deleteAllUserDocs('u', 't', const []), throwsException);
    });

    test('200 va 404 muvaffaqiyat hisoblanadi', () async {
      expect(await client(200).deleteAllUserDocs('u', 't', const []), 0);
      expect(await client(404).deleteAllUserDocs('u', 't', const []), 0);
    });
  });
}
