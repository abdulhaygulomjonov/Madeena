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


## Package / Namespace izohi
- `applicationId`: `uz.madeena.app` (Play Store identifikatori).
- Kotlin `namespace`: `uz.sanalar.app` (tarixiy `sanalar.apk` nomidan meros qolgan; `MethodChannel` va `Manifest` komponentlari shu nomga bog'langan).


## Manual Sync Verification (`#94`)
Run `./app/verify-sync.sh` before release builds to verify offline/cloud sync invariants manually.

## Verified Modular Splits (`#51`, `#63`, `#88`, `#89`)
- `#88` `original_grid_screen.dart` (426 lines): already split into 4 `part` files (`original_grid_helpers.dart`, `original_grid_menus.dart`, `original_grid_row_form.dart`, `original_grid_edit.dart`).
- `#89` `settings_widgets.dart` split into `_PrefRow` + `settings_profile_tile.dart` (`_ProfileTile`), both registered in `settings_screen.dart`.
- `#51` `original_tables_screen.dart` (323 lines, `part 'original_tables_actions.dart'`), `focus_setup_view.dart` (330 lines, `part of 'focus_screen.dart'`), `settings_screen.dart` (modularized via `settings_widgets.dart` + `settings_profile_tile.dart`).
- `#63` Native Kotlin layer (31 focused files, every file under 470 lines): `FloatBtn*` (5 files), `LockScreen*` (2 files), `NativeApi*` (2 files), `Timeline*` (2 files), `TrackerWidget.kt`, `Notif*` (2 files).
