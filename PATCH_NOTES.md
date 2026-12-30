# Patch 5 — Qamrov hujjati + extras test + release (kumulativ)

## Yangi
- `docs/DATA_COVERAGE.md` — har bir ma'lumot turi qayerga ketadi (Firestore/eksport)
- `docs/RELEASE_SIGNING.md` — release imzo qadamlari
- `app/test/record_codec_extras_test.dart` — ext-avatar/native qamrov testi

## Muhim topilma (kod tahlili)
`RecordCodec` allaqachon `avatar` va `native` ni `ext-*` kalitlari sifatida **meta** kolleksiyaga proyeksiya qiladi.
Limitcha: 850000 belgi (JSON) + ExtrasSync 850 KB fayl.
Demak extras Firestore yo'lida — asosiy tashuvchi pack → project → outbox → Firestore.

## Oldingi patchlar (shu ZIP da)
- Avatar 850 KB hard limit
- SyncWorker Drive retired
- Drive auto-write off
- Conflict UI removed
- Parallel fetch
- Play Data safety + privacy notes
- GoogleAuthService helper

## O'chirish
conflict_dialog.dart (DELETE.txt)

## Qolgan minimal
- GoogleAuth ni promoService bilan ixtiyoriy birlashtirish (hozir ishlaydi)
- Firestore rules emulator CI (mavjud test/firestore_rules)
- Haqiqiy release keystore (sizda)

## Oxirgi tekshiruv
PATCH_NOTES oldingi ro'yxat + DATA_COVERAGE bo'yicha qamrovni telefonda tasdiqlash.
