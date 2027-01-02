# Madeena

Vazifalar, kun jadvali, namoz vaqtlari, fokus, zikr va jadvallar uchun offline-first Android ilova (Flutter + Kotlin).
Akkauntsiz to‘liq ishlaydi; Google bilan kirilsa, Cloud Firestore orqali sinxronlanadi.

| Papka | Ichida |
|---|---|
| `app/` | Flutter ilova, Android native kod, testlar, Firestore qoidalari |
| `docs/` | Maxfiylik sahifalari, admin panel, sozlash qo‘llanmalari |
| `.github/workflows/` | `build.yml` (analyze, test, APK/AAB), `firestore-rules.yml`, yordamchi workflow’lar |

## Boshlash
- Build va test: [app/README.md](app/README.md)
- Arxitektura: [app/ARCHITECTURE.md](app/ARCHITECTURE.md), [sinxron](docs/SYNC_ARCHITECTURE.md)
- Xavfsizlik va ma’lum cheklovlar: [app/SECURITY.md](app/SECURITY.md)
- Release: [imzo](docs/RELEASE_SIGNING.md), [Firebase](docs/FIREBASE_SETUP.md), [qo‘lda tekshiruv](app/VERIFICATION.md)


## Hujjatlar indeksi
- [Arxitektura](app/ARCHITECTURE.md)
- [Xavfsizlik](app/SECURITY.md)
- [Play Store ruxsatlari](app/PLAY_STORE.md)
- [Release imzolash](docs/RELEASE_SIGNING.md)
- [Data Safety javoblari](docs/DATA_SAFETY_ANSWERS.md)
- [Maxfiylik siyosati](docs/privacy.html)
- [Akkauntni o'chirish](docs/delete-account.html)


## Manual Sync Verification (`#94`)
Run `./app/verify-sync.sh` before release builds to verify offline/cloud sync invariants manually.
