import '../models/keys.dart';
import 'sync_data_probe.dart';

/// Foydalanuvchiga ko'rsatiladigan yagona sinxron holatlari.
enum SyncPhase {
  /// Mehmon rejimi (akkaunt ulanmagan): yuqori panelda bezovta qilmaydi.
  guest,

  /// Hammasi saqlangan va bulut bilan sinxronlangan.
  synced,

  /// Internet yo'q: o'zgarishlar telefonda va outbox'da xavfsiz saqlanmoqda.
  offline,

  /// N ta o'zgarish bulutga yuborilmoqda.
  syncing,

  /// Oxirgi urinishda xato yuz berdi, backoff bilan qayta uriniladi.
  error,
}

/// Yuqori panel va sozlamalar ekrani uchun sinxron holat modeli.
class SyncStatusState {
  final SyncPhase phase;
  final int pendingOps;
  final bool online;
  final bool linked;
  final String uid;
  final String email;
  final String lastError;
  final int lastSyncAtMs;
  final AccountMismatchInfo? accountMismatch;

  const SyncStatusState({
    this.phase = SyncPhase.guest,
    this.pendingOps = 0,
    this.online = true,
    this.linked = false,
    this.uid = '',
    this.email = '',
    this.lastError = '',
    this.lastSyncAtMs = 0,
    this.accountMismatch,
  });

  /// Foydalanuvchiga ko'rsatiladigan aniq o'zbekcha matn.
  /// Mehmon rejimida bo'sh qaytadi (bezovta qilmaslik uchun).
  String get label {
    if (!linked || phase == SyncPhase.guest) return '';
    if (phase == SyncPhase.offline) {
      return 'Offline: telefonda saqlanmoqda';
    }
    if (phase == SyncPhase.syncing && pendingOps > 0) {
      return '$pendingOps ta o‘zgarish yuborilmoqda';
    }
    if (pendingOps > 0 && phase == SyncPhase.error) {
      return 'Xato, qayta urinish';
    }
    if (phase == SyncPhase.error) {
      return 'Xato, qayta urinish';
    }
    if (pendingOps > 0) {
      return '$pendingOps ta o‘zgarish yuborilmoqda';
    }
    return 'Saqlangan va sinxronlangan';
  }

  SyncStatusState copyWith({
    SyncPhase? phase,
    int? pendingOps,
    bool? online,
    bool? linked,
    String? uid,
    String? email,
    String? lastError,
    int? lastSyncAtMs,
    AccountMismatchInfo? accountMismatch,
    bool clearMismatch = false,
  }) {
    return SyncStatusState(
      phase: phase ?? this.phase,
      pendingOps: pendingOps ?? this.pendingOps,
      online: online ?? this.online,
      linked: linked ?? this.linked,
      uid: uid ?? this.uid,
      email: email ?? this.email,
      lastError: lastError ?? this.lastError,
      lastSyncAtMs: lastSyncAtMs ?? this.lastSyncAtMs,
      accountMismatch: clearMismatch ? null : (accountMismatch ?? this.accountMismatch),
    );
  }
}

/// Boshqa Google akkauntga o'tishda ma'lumotlar aralashmasligi uchun ogohlantirish.
class AccountMismatchInfo {
  final String previousEmail;
  final String nextEmail;
  final UserDataSummary localSummary;

  const AccountMismatchInfo({
    required this.previousEmail,
    required this.nextEmail,
    required this.localSummary,
  });
}

/// Cloud Firestore `users/{uid}/{collection}/{docId}` dagi yozuv formati.
class SyncRecord {
  static const int currentSchemaVersion = 1;

  final String id;
  final String collection;
  final Map<String, Object?> payload;

  /// Server `REQUEST_TIME` (ms). Hali yuborilmagan lokal yozuvda `0`.
  final int serverUpdatedAtMs;

  /// Tombstone: o'chirilgan bo'lsa server vaqti (ms), aks holda `null`.
  final int? deletedAtMs;

  final String deviceId;
  final int schemaVersion;
  final String lastOpId;

  const SyncRecord({
    required this.id,
    required this.collection,
    required this.payload,
    this.serverUpdatedAtMs = 0,
    this.deletedAtMs,
    required this.deviceId,
    this.schemaVersion = currentSchemaVersion,
    this.lastOpId = '',
  });

  bool get isDeleted => deletedAtMs != null;

  SyncRecord copyWith({
    String? id,
    String? collection,
    Map<String, Object?>? payload,
    int? serverUpdatedAtMs,
    int? deletedAtMs,
    String? deviceId,
    int? schemaVersion,
    String? lastOpId,
  }) {
    return SyncRecord(
      id: id ?? this.id,
      collection: collection ?? this.collection,
      payload: payload ?? this.payload,
      serverUpdatedAtMs: serverUpdatedAtMs ?? this.serverUpdatedAtMs,
      deletedAtMs: deletedAtMs,
      deviceId: deviceId ?? this.deviceId,
      schemaVersion: schemaVersion ?? this.schemaVersion,
      lastOpId: lastOpId ?? this.lastOpId,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        K.id: id,
        K.collection: collection,
        K.payload: payload,
        K.serverUpdatedAtMs: serverUpdatedAtMs,
        K.deletedAtMs: deletedAtMs,
        K.deviceId: deviceId,
        K.schemaVersion: schemaVersion,
        K.lastOpId: lastOpId,
      };

  factory SyncRecord.fromJson(Map<String, Object?> json) => SyncRecord(
        id: json[K.id]?.toString() ?? '',
        collection: json[K.collection]?.toString() ?? '',
        payload: (json[K.payload] as Map?)?.cast<String, Object?>() ?? const {},
        serverUpdatedAtMs: (json[K.serverUpdatedAtMs] as num?)?.toInt() ?? 0,
        deletedAtMs: (json[K.deletedAtMs] as num?)?.toInt(),
        deviceId: json[K.deviceId]?.toString() ?? '',
        schemaVersion: (json[K.schemaVersion] as num?)?.toInt() ?? currentSchemaVersion,
        lastOpId: json[K.lastOpId]?.toString() ?? '',
      );
}

enum OutboxOpType { upsert, delete }

/// Outbox navbatidagi bitta idempotent operatsiya.
class SyncOutboxOp {
  /// Takror yuborishga chidamlilik kaliti (bir operatsiya ikki marta qo'shilmaydi).
  final String opId;
  final String collection;
  final String docId;
  final OutboxOpType type;
  final Map<String, Object?> payload;
  final String deviceId;
  final int schemaVersion;
  final int createdSeq;
  final int attempts;
  final int nextRetryAtMs;

  const SyncOutboxOp({
    required this.opId,
    required this.collection,
    required this.docId,
    required this.type,
    required this.payload,
    required this.deviceId,
    this.schemaVersion = SyncRecord.currentSchemaVersion,
    required this.createdSeq,
    this.attempts = 0,
    this.nextRetryAtMs = 0,
  });

  SyncOutboxOp copyWith({
    int? attempts,
    int? nextRetryAtMs,
  }) =>
      SyncOutboxOp(
        opId: opId,
        collection: collection,
        docId: docId,
        type: type,
        payload: payload,
        deviceId: deviceId,
        schemaVersion: schemaVersion,
        createdSeq: createdSeq,
        attempts: attempts ?? this.attempts,
        nextRetryAtMs: nextRetryAtMs ?? this.nextRetryAtMs,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        K.opId: opId,
        K.collection: collection,
        K.docId: docId,
        K.type: type.name,
        K.payload: payload,
        K.deviceId: deviceId,
        K.schemaVersion: schemaVersion,
        K.createdSeq: createdSeq,
        K.attempts: attempts,
        K.nextRetryAtMs: nextRetryAtMs,
      };

  factory SyncOutboxOp.fromJson(Map<String, Object?> json) => SyncOutboxOp(
        opId: json[K.opId]?.toString() ?? '',
        collection: json[K.collection]?.toString() ?? '',
        docId: json[K.docId]?.toString() ?? '',
        type: OutboxOpType.values.firstWhere(
          (e) => e.name == json[K.type],
          orElse: () => OutboxOpType.upsert,
        ),
        payload: (json[K.payload] as Map?)?.cast<String, Object?>() ?? const {},
        deviceId: json[K.deviceId]?.toString() ?? '',
        schemaVersion: (json[K.schemaVersion] as num?)?.toInt() ?? SyncRecord.currentSchemaVersion,
        createdSeq: (json[K.createdSeq] as num?)?.toInt() ?? 0,
        attempts: (json[K.attempts] as num?)?.toInt() ?? 0,
        nextRetryAtMs: (json[K.nextRetryAtMs] as num?)?.toInt() ?? 0,
      );
}
