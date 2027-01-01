import 'package:flutter/services.dart';
import '../../features/promo/promo_service.dart';
import '../app_log.dart';

/// Firebase Console → Project settings → Android ilova (uz.madeena.app) → "App ID".
/// Bo'sh bo'lsa App Check o'chiq turadi va ilova avvalgidek ishlaydi.
const String firebaseAndroidAppId = String.fromEnvironment('ML_FB_APP_ID', defaultValue: '');

const appCheckHeader = 'X-Firebase-AppCheck';
const _channel = MethodChannel('uz.sanalar.app/native');
const _hosts = {'firestore.googleapis.com', 'identitytoolkit.googleapis.com'};

/// Firebase so'rovlariga `X-Firebase-AppCheck` sarlavhasini qo'shadi.
Future<Map<String, String>> appCheckHeaders(Uri url, [Map<String, String>? headers]) async {
  final out = <String, String>{...?headers};
  if (firebaseAndroidAppId.isEmpty || !_hosts.contains(url.host)) return out;
  try {
    final token = await _channel.invokeMethod<String>('appCheckToken', {
      'appId': firebaseAndroidAppId,
      'apiKey': FirebasePromoConfig.apiKey,
      'projectId': FirebasePromoConfig.projectId,
    }).timeout(const Duration(seconds: 8));
    if (token != null && token.isNotEmpty) out[appCheckHeader] = token;
  } catch (e, st) {
    AppLog.error(e, st, 'app_check');
  }
  return out;
}
