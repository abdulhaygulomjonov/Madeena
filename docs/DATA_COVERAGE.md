# Ma'lumot qamrovi — Firestore + eksport/import

Manba: `RecordCodec.project`, `ExtrasSync`, `FirestoreSyncClient.userCollections`.

## Firestore kolleksiyalari (`users/{uid}/...`)

| Kolleksiya | Kalit misollari | Manba |
|------------|-----------------|-------|
| tasks | tasks-* | data.tasks |
| tables | tbl-*, row-* | data.tb.tables (+ qatorlar alohida) |
| dates | dates-* | data.dates |
| timeline | tl-* | prefs home-timeline |
| blocks | daily-*, blocks-*, acts-* | data |
| memos | memo-* | prefs nd-memos |
| prefs | pref-* | x.prefs (g-* va lokal skip qilinadi) |
| meta | data-log, data-bdone, data-sn, data-zk, pref-nd-v1, **ext-avatar**, **ext-native** | data maps + extras |
| counters | own counter | sinxron hisoblagich |

## Extras (avatar + native)

- `ExtrasSync.snapshot()` → pack `x.avatar`, `x.native`
- `RecordCodec.project` → `ext-avatar`, `ext-native` (meta kolleksiya)
- Limitcha: fayl **850 KB** (`ExtrasSync.maxAvatarBytes`); JSON uzunligi **850000** (`RecordCodec._maxExtra`)
- Native: keep, lockScr, assist (ast)

## Eksport/import (fayl)

- `MigrationService` / UnifiedStore envelope `{app, v:3, u, data, ls, x}`
- PIN va g-* kalitlar eksportga kirmaydi
- Eski v2 format qo'llab-quvvatlanadi

## Native launcher sozlamalari

| Sozlama | Qamrov |
|---------|--------|
| keep (foreground) | ext-native → Firestore meta |
| lockScr | ext-native |
| assist (yordamchi tugma) | ext-native |
| notif / vidjet | asosan lokal + native; to'liq cross-device sinxron cheklangan bo'lishi mumkin |

## Yo'qotish himoyasi

| Holat | Xulq |
|-------|------|
| Avatar > 850 KB | yuborilmaydi (log) |
| Yozuv JSON > 900000 bayt | skip (RecordSync) |
| Firestore doc > ~900 KiB | client rad etadi |
| log/bdone/sn/zk bitta hujjat | data-* kalitlari; juda katta bo'lsa skip |

## Drive

Avtomatik yozish o'chirilgan. Pack o'qish/yozish hali CloudSync uchun ishlatiladi (exportPack/applySynced). Drive fayllari o'chirilmaydi.
