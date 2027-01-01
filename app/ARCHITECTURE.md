# Arxitektura

```
lib/
  app/        tema (AppTokens), router, lokalizatsiya (StringsUz, UiStr)
  core/       storage (UnifiedStore, PrefsStore, MigrationService, AppDb),
              cloud (AccountSyncService, CloudSyncService, CrashReporter),
              security (PinHash), native_bridge (NativeChannel)
  features/   home, tasks, focus, timeblock, tables, notes, calendar,
              library (DaloilScreen, ContentService), onboarding (OnboardingOverlay, PermissionGate, PinLockScreen),
              promo (PromoService), drawer_apps (AppsScreen, AppDrawer), settings
android/.../kotlin/uz/sanalar/app/
  vidjetlar, qulf ekrani, bildirishnomalar, yordamchi tugma, GAuth, CrashApp/CrashActivity
docs/
  privacy.html, delete-account.html, admin/index.html
```

- **Holat:** asosan Riverpod; ekranga xos holat `setState` bilan. Jadval ekranlari konvertni (`env`) to‘g‘ridan-to‘g‘ri tahrirlaydi.
- **Qulf:** `LockGate` (`MaterialApp.builder`) `navProvider.unlocked == false` bo‘lsa butun `Navigator`ni yashiradi.
- **Kalitlar:** Map kalitlari satr bilan emas, `core/models/keys.dart` dagi `K` orqali yoziladi (`test/map_keys_test.dart`).
- **Ma’lumot formati:** `../docs/DATA_FORMAT.md`.
- **Sinxron:** `../docs/SYNC_ARCHITECTURE.md`.
- **Saqlash va Eksport/Import:** `UnifiedStore` bitta JSON "envelope" (`{app, v:3, u, data, ls}`) + `PrefsStore`. `MigrationService` sinxron paketi bilan bir xil `{app, v:3, u, data, ls, x}` formatida eksport/import qiladi (PIN, email va `g-*` kalitlarsiz), eski `{v:2, ts, ls}` formatini ham qo‘llab-quvvatlaydi. `AppDb` eski `kv_blobs` migratsiyasi uchun saqlanadi.
- **Kontent va Monitoring:** `ContentService` Firestore REST orqali `daloil`, `hadiths` va `content_meta/version` ni `g-*` kesh kalitlari bilan yuklaydi. `CrashReporter` release xatolarini `crash_reports` ga yuboradi.
- **Katta ekranlar `part` fayllarga bo‘lingan** (`focus_*`, `time_block_*`, `original_grid_*`). `part of` fayllar import e'lon qilmaydi.
- **Chegara:** bitta Dart fayl 1000 qatordan oshmasin (`test/architecture_test.dart`), `catch` bloklarida `AppLog.error` ishlatilsin (`test/no_silent_catch_test.dart`).
