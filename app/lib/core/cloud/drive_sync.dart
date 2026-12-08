import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../native_bridge/native_channel.dart';
import '../storage/migration_service.dart';
import '../storage/prefs_store.dart';

class DriveBackupFile {
  final String id;
  final String name;
  final String modifiedTime;
  final int sizeBytes;
  const DriveBackupFile({
    required this.id,
    required this.name,
    required this.modifiedTime,
    required this.sizeBytes,
  });
}

/// Google Drive `appDataFolder` backup & restore service (1:1 compatible with `block-01.js` `gSync`).
class DriveSyncService {
  static const EventChannel _events = EventChannel('uz.sanalar.app/native_events');

  final NativeChannel _native;
  final PrefsStore _prefs;
  final MigrationService _migration;

  String? _accessToken;
  DateTime? _tokenExpiry;

  DriveSyncService(this._native, this._prefs, this._migration);

  bool get hasValidToken =>
      _accessToken != null &&
      _accessToken!.isNotEmpty &&
      _tokenExpiry != null &&
      DateTime.now().isBefore(_tokenExpiry!.subtract(const Duration(seconds: 60)));

  /// Requests a Google OAuth token via native `GAuth.authorize` / `pick` (`gTok` event).
  Future<String> obtainToken({bool interactive = true}) async {
    if (hasValidToken) return _accessToken!;

    final completer = Completer<String>();
    late StreamSubscription sub;
    sub = _events.receiveBroadcastStream().listen((raw) {
      if (raw is Map && raw['type'] == 'gTok') {
        sub.cancel();
        final ok = raw['ok'] == true;
        final token = raw['token']?.toString() ?? '';
        final expiresSec = (raw['expiresSec'] as num?)?.toInt() ?? 3000;
        final err = raw['err']?.toString() ?? 'Google kirish xatosi';
        if (ok && token.isNotEmpty) {
          _accessToken = token;
          _tokenExpiry = DateTime.now().add(Duration(seconds: expiresSec));
          unawaited(_fetchAndStoreEmail(token));
          completer.complete(token);
        } else {
          completer.completeError(Exception(err));
        }
      }
    });

    await _native.gAuth(interactive);

    return completer.future.timeout(
      const Duration(seconds: 60),
      onTimeout: () {
        sub.cancel();
        throw TimeoutException('Google javob bermadi');
      },
    );
  }

  Future<void> _fetchAndStoreEmail(String token) async {
    try {
      final res = await http.get(
        Uri.parse('https://www.googleapis.com/oauth2/v2/userinfo'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        final email = j['email']?.toString() ?? '';
        final name = j['name']?.toString() ?? '';
        if (email.isNotEmpty) await _prefs.setString(PrefsKeys.gEmail, email);
        if (name.isNotEmpty) await _prefs.setString(PrefsKeys.gName, name);
      }
    } catch (_) {}
  }

  Future<List<DriveBackupFile>> listBackups({bool interactive = true}) async {
    final token = await obtainToken(interactive: interactive);
    final uri = Uri.parse(
      'https://www.googleapis.com/drive/v3/files'
      '?spaces=appDataFolder'
      '&fields=files(id,name,modifiedTime,size)'
      '&orderBy=modifiedTime%20desc',
    );
    final res = await http.get(uri, headers: {'Authorization': 'Bearer $token'});
    if (res.statusCode != 200) {
      throw Exception('Drive ro’yxat xatosi (${res.statusCode})');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final files = (data['files'] as List?) ?? [];
    return files.map((f) {
      final m = f as Map<String, dynamic>;
      return DriveBackupFile(
        id: m['id']?.toString() ?? '',
        name: m['name']?.toString() ?? 'backup.json',
        modifiedTime: m['modifiedTime']?.toString() ?? '',
        sizeBytes: int.tryParse(m['size']?.toString() ?? '0') ?? 0,
      );
    }).toList();
  }

  Future<String> uploadBackup({String fileName = 'madeena-backup.json'}) async {
    final token = await obtainToken(interactive: true);
    final snapshot = await _migration.exportSnapshotJson();

    const boundary = 'madeena_drive_boundary_v2';
    final meta = jsonEncode({
      'name': fileName,
      'parents': ['appDataFolder'],
    });
    final body = '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '$meta\r\n'
        '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '$snapshot\r\n'
        '--$boundary--';

    final res = await http.post(
      Uri.parse('https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'multipart/related; boundary=$boundary',
      },
      body: utf8.encode(body),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Drive yuklash xatosi (${res.statusCode})');
    }
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    return j['id']?.toString() ?? '';
  }

  Future<int> restoreBackup(String fileId) async {
    final token = await obtainToken(interactive: true);
    final res = await http.get(
      Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId?alt=media'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode != 200) {
      throw Exception('Drive yuklab olish xatosi (${res.statusCode})');
    }
    return _migration.importSnapshotJson(res.body);
  }
}

final driveSyncProvider = Provider<DriveSyncService>((ref) {
  return DriveSyncService(
    ref.watch(nativeChannelProvider),
    ref.watch(prefsStoreProvider),
    ref.watch(migrationServiceProvider),
  );
});
