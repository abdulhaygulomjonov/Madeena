import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/features/notifications/push_service.dart';

class FakeDevice implements PushDevice {
  PushState s = const PushState(available: true, device: 'device-0000-0000-0001');
  bool allow = true;
  String? tok = 'token-1';
  int deleted = 0;

  @override
  Future<PushState> state() async => s;
  @override
  Future<void> save({required bool on, required String uid}) async =>
      s = PushState(available: s.available, on: on, uid: uid, device: s.device);
  @override
  Future<String?> token() async => tok;
  @override
  Future<void> deleteToken() async => deleted++;
  @override
  Future<bool> requestPermission() async => allow;
}

class FakeRegistry implements PushRegistry {
  final docs = <String, String>{};
  bool offline = false;

  @override
  Future<String> signIn({required bool interactive}) async {
    if (offline) throw Exception('offline');
    return 'u1';
  }

  @override
  Future<void> put(String uid, String device, String token) async => docs['$uid/$device'] = token;
  @override
  Future<void> remove(String uid, String device) async => docs.remove('$uid/$device');
}

void main() {
  late FakeDevice d;
  late FakeRegistry r;
  late PushService s;
  setUp(() {
    d = FakeDevice();
    r = FakeRegistry();
    s = PushService(d, r);
  });

  test('yoqish token yozadi', () async {
    expect(await s.enable(), PushResult.ok);
    expect(r.docs.values, ['token-1']);
    expect(d.s.on, isTrue);
  });

  test('ruxsat berilmasa hech narsa yozilmaydi', () async {
    d.allow = false;
    expect(await s.enable(), PushResult.denied);
    expect(r.docs, isEmpty);
  });

  test('o\'chirish tokenni bekor qiladi', () async {
    await s.enable();
    await s.disable();
    expect(r.docs, isEmpty);
    expect(d.deleted, 1);
    expect(d.s.on, isFalse);
  });

  test('oflayn o\'chirish keyingi ochilishda yakunlanadi', () async {
    await s.enable();
    r.offline = true;
    await s.disable();
    expect(d.s.on, isFalse);
    expect(r.docs, isNotEmpty);
    r.offline = false;
    await s.sync();
    expect(r.docs, isEmpty);
  });

  test('yangilangan token qayta yoziladi', () async {
    await s.enable();
    d.tok = 'token-2';
    await s.sync();
    expect(r.docs.values, ['token-2']);
  });

  test('rozilik bo\'lmasa sync hech narsa qilmaydi', () async {
    await s.sync();
    expect(r.docs, isEmpty);
    expect(d.deleted, 0);
  });
}
