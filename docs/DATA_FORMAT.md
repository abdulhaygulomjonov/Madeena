# Ma'lumot formati

Konvert (`UnifiedStore`): `{app: 'sanalar-va-vazifalar', v: 3, u, data, ls}`.
`u` — oxirgi o'zgarish vaqti (ms). Yetishmagan kalitlarni `UnifiedStore.gNorm` to'ldiradi.
Sinxron va eksport paketiga `x` bo'limi qo'shiladi (`ARCHITECTURE.md`).

## `data` kalitlari

| Kalit | Turi | Yozuv |
|---|---|---|
| `dates` | ro'yxat | `{id, t, d: 'YYYY-MM-DD', rd?, rt?}` (`DateItem`) |
| `tasks` | ro'yxat | eski vazifalar `{t, g, s, d, x}` (`LegacyTask`), Timeline'ga ko'chiriladi |
| `acts` | ro'yxat | Time block faoliyati `{id, n, i, c}` |
| `blocks` | ro'yxat | `{id, a, d, s: 'HH:mm', e: 'HH:mm', title, desc, rp?, rep?, n?}` |
| `bdone` | map | `'blokId\|YYYY-MM-DD': 1` |
| `tb` | map | `{tags, tables, open}` — jadvallar |
| `stw` | ro'yxat | statistikaga chiqarilgan jadval kartalari `{tid, k, c}` |
| `cats` | ro'yxat | `{id, t}` |
| `daily`, `log`, `lib`, `ttags`, `sn`, `zk` | — | boshlang'ich qiymatlari `gNorm` da |

`f40` kaliti olib tashlangan bo'lim qoldig'i: `gNorm` uni o'chiradi.

## `data` dan tashqarida (`PrefsStore`)

- `home-timeline`: asosiy vazifalar ro'yxati (`TimelineItem.toJson`).
- `nd-memos`: maxsus bildirishnomalar (`Memo.toJson`).
- `nd-v1`: fokus holati va seanslar.

Yozuvlarning bulutdagi kalitlari: `core/cloud/record_codec.dart`.
