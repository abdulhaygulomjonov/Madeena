# FEATURE_MATRIX.md — Madeena / Muslim lifestyle (1:1 Flutter + Kotlin Rewrite)

**Source of truth:** `Muslimlifestyle-main.zip` (`index.html`, `assets/js/block-01.js`..`block-07.js`, `promo.js`, `assets/img/*` \[467 files\], `native/*.java` \[27 classes\], `native/res/*` \[39 files\], `native/inject.py`, `FIREBASE-SOZLASH.md`, `firestore.rules`). **Identifiers:** `applicationId`: `uz.madeena.app` | Native Kotlin package: `uz.sanalar.app` | Keystore: `debug.keystore` (`androiddebugkey` / `android`). **Status Legend:** `⬜ Pending` | `🟨 In Progress` | `✅ Done`

## 1. Target Project Structure

```
lib/
  main.dart
  app/
    app.dart
    router.dart
    back_handler.dart
    theme/
      app_tokens.dart          # Programmatically extracted from index.html <style> blocks
      app_theme.dart           # ThemeExtension + light/dark/auto ThemeData
    l10n/
      strings_uz.dart          # Verbatim Uzbek (Latin) + Arabic strings
  core/
    storage/
      app_db.dart              # Drift/Isar DB (tables, tasks, 40-day, notes, timeline)
      prefs_store.dart         # SharedPreferences/Hive (15+ localStorage keys)
      migration_service.dart   # Drive snapshot + JSON import + legacy WebView LocalStorage import
    native_bridge/
      native_channel.dart      # MethodChannel + EventChannel wrapping all 82 NativeApi methods
    widgets/
      bottom_nav.dart          # 5-tab pill bar (Bosh sahifa, Vazifalar, Fokus, Statistika, 40)
      top_bar.dart             # Drawer/Back, Title, Home, Calendar, Fokus shop/trophy/char
      modal_sheet.dart         # mdl / mclose / bottom sheet / picker (pkO)
      rich_text_editor.dart    # **bold**, underline, highlight, color, clear, select-all (rtHtml)
      floating_btn.dart        # In-app fallback / sync with FloatBtn
  features/
    home/                      # vh (Hadith card, clock, prayer-time timeline)
    tasks/                     # v4 (Hammasi / Bajarilmagan / Bajarilgan, Yangi vazifa)
    focus/                     # vfo (Mascot Qalb 12-frame, 12 islands, garden, trees, timer)
    stats/                     # vz / v1 (Stats charts, table visualizations, 40-day history)
    forty_days/                # vf / f40 (40-day tracker, silhouette, modes, period)
    drawer_apps/               # dw + va (Side drawer & Ilovalar grid)
    settings/                  # vs (Google sign-in, backup/restore, prefs, lock, launcher, blocker)
    notifications/             # Notif settings, sound picker/preview, Boot/Alarm sync
    notes/                     # ntO (Eslatmalar with tags, search, rich text)
    dates/                     # v2 (Muhim sanalar + reminders)
    timeline_editor/           # v6 / tleO (Kun jadvali, Faoliyatlar, blocks, book catalog)
    tables/                    # vt + vg (Table list + 2D virtualized spreadsheet grid)
    mini_apps/                 # Sunnat, Qur'on, Tazkiyatun, Mujoohadat, Iymon, Islom, Ehson
    library/                   # vm (Daloil ul-Xayrot) & vl (Mutolaa 15 topics)
    calculator/                # clcPg (Hisoblagich, full-screen portrait & landscape)
    store/                     # fkO (Shop, stars, badges, characters, themes)
    promo/                     # mlPromo (Firebase Auth + Firestore REST promo & admin)
    vault/                     # Yashirin ombor (20s home-icon long-press, media vault)
    export/                    # expPg (HTML + JSON export)
    onboarding/                # First-run: Google Sign-in -> PermGate -> PIN/Bio Lock
    launcher/                  # hmO (Minimalist HOME launcher mode, folders, wallpaper)

android/app/src/main/kotlin/uz/sanalar/app/
  MainActivity.kt, NativeApi.kt, CrashApp.kt, CrashActivity.kt,
  GAuth.kt, Store.kt, Notif.kt, NotifReceiver.kt, BootReceiver.kt,
  Live.kt, SndPreview.kt, KeepService.kt, LockService.kt, LockScreenActivity.kt,
  TimelineWidget.kt, TimelineService.kt, TrackerWidget.kt,
  FloatBtn.kt, PermGate.kt, Blk.kt, BlkService.kt, NotifFilter.kt,
  Filtr.kt, Site.kt, Sess.kt, AskActivity.kt, BlockActivity.kt

```

## 2. Views (`<section class="view">`)

| HTML ID | Tab / App Key | Title (UZ) | Source JS | Target Dart File | Status | 
| ----- | ----- | ----- | ----- | ----- | ----- | 
| `#vh` | `TAB='home'` | Bosh sahifa | `index.html`, `block-01.js`, `block-07.js` | `lib/features/home/home_screen.dart` | ✅ | 
| `#v4` | `TAB='tasks'` | Vazifalar | `block-01.js` | `lib/features/tasks/tasks_screen.dart` | ✅ | 
| `#vfo` | `TAB='focus'` | Fokus | `index.html` (scripts #30–#32) | `lib/features/focus/focus_screen.dart` | ✅ | 
| `#v1` | `TAB='stats'` | Statistika | `block-01.js`, `block-02.js` | `lib/features/stats/stats_screen.dart` | ✅ | 
| `#vf` | `TAB='f40'` | 40 | `block-02.js` | `lib/features/forty_days/forty_days_screen.dart` | ✅ | 
| `#vs` | `TAB='set'` | Sozlamalar | `block-01.js`, `block-05.js`, `block-06.js` | `lib/features/settings/settings_screen.dart` | ✅ | 
| `#va` | `APP=''` | Ilovalar | `index.html`, `block-05.js` | `lib/features/drawer_apps/apps_screen.dart` | ✅ | 
| `#vz` | `APP='zikr'` | Zikr | `block-01.js` | `lib/features/mini_apps/zikr_screen.dart` | ✅ | 
| `#v2` | `APP='dates'` | Muhim sanalar | `block-01.js` | `lib/features/dates/dates_screen.dart` | ✅ | 
| `#vt` | `APP='tables'` (list) | Table tracker | `block-01.js` | `lib/features/tables/tables_list_screen.dart` | ✅ | 
| `#vg` | `APP='tables'` (open) | Jadval (Grid) | `block-01.js` + `block-04.js` | `lib/features/tables/table_grid_screen.dart` | ✅ | 
| `#v6` | `APP='acts'` | Kun jadvali / Bugun | `block-01.js` + `block-07.js` | `lib/features/timeline_editor/timeline_editor_screen.dart` | ✅ | 
| `#vm` | `APP='mut'` | Daloil ul-Xayrot | `index.html`, `block-01.js` | `lib/features/library/daloil_screen.dart` | ✅ | 
| `#vl` | `APP='lib'` | Mutolaa (15 topics) | `index.html` (script #14) | `lib/features/library/mutolaa_screen.dart` | ✅ | 

## 3. Overlays, Modals, Full-Screen Mini-Apps & Dialogs

| ID / Hook | Name / Purpose | Source | Target Dart File | Status | 
| ----- | ----- | ----- | ----- | ----- | 
| `mdl` / `mclose` | Universal modal & bottom action sheet | `block-01.js` | `lib/core/widgets/modal_sheet.dart` | ✅ | 
| `pkO` / `selClose` | Custom select picker overlay | `block-01.js` | `lib/core/widgets/picker_overlay.dart` | ✅ | 
| `calO` / `closeCal` | Calendar date picker overlay | `block-01.js` | `lib/core/widgets/calendar_overlay.dart` | ✅ | 
| `dw` / `dwOpen` | Side navigation drawer (swipe + button) | `index.html` (#20) | `lib/features/drawer_apps/app_drawer.dart` | ✅ | 
| `lock` / `showLock` | 4-digit PIN setup/unlock + Biometric | `block-01.js` | `lib/features/onboarding/pin_lock_screen.dart` | ✅ | 
| `permGate` / `pgShow` | Sequential Android permissions gate | `block-01.js` | `lib/features/onboarding/perm_gate_screen.dart` | ✅ | 
| `ggShow` | First-run Google sign-in prompt | `block-01.js` | `lib/features/onboarding/google_gate_screen.dart` | ✅ | 
| `ntO` / `ntOpen` / `ntBackHook` | Eslatmalar (Notes + tags + search + rich text) | `index.html` (#22) | `lib/features/notes/notes_screen.dart` | ✅ | 
| `expPg` / `expOpen` | Eksport (HTML & JSON full backup export) | `index.html` (#24) | `lib/features/export/export_screen.dart` | ✅ | 
| `clcPg` / `clcOpen` | Calculator (Hisoblagich, portrait + landscape) | `index.html` (#16) | `lib/features/calculator/calculator_screen.dart` | ✅ | 
| `fkO` / `fkShop` / `fkBadges` / `fkChars` | Fokus Store (stars, themes, badges, mascot skins) | `index.html` (#32) | `lib/features/store/store_overlay.dart` | ✅ | 
| `mlPromo` | Promo code redemption & Admin CRUD | `promo.js` | `lib/features/promo/promo_dialog.dart` | ✅ | 
| `snO` / `snG` / `snH` | Sunnat (groups, items, amal toggle, timeline, rich text) | `block-03.js` | `lib/features/mini_apps/group_journal_screen.dart` | ✅ | 
| `qrO` / `qrG` / `qrH` | Qur’on (groups, items, amal toggle, timeline, rich text) | `block-03.js` | `lib/features/mini_apps/group_journal_screen.dart` | ✅ | 
| `tnO` / `tnG` / `tnH` | Tazkiyatun nafs | `block-03.js` | `lib/features/mini_apps/group_journal_screen.dart` | ✅ | 
| `mjO` / `mjG` / `mjH` | Mujoohadat ush-Shaytoon | `block-03.js` | `lib/features/mini_apps/group_journal_screen.dart` | ✅ | 
| `imnO` / `imnG` / `imnH` | Iymon | `block-03.js` | `lib/features/mini_apps/group_journal_screen.dart` | ✅ | 
| `islO` / `islG` / `islH` | Islom | `block-03.js` | `lib/features/mini_apps/group_journal_screen.dart` | ✅ | 
| `ehO` / `ehDyn` | Ehson + dynamic custom mini-apps | `block-03.js` | `lib/features/mini_apps/ehson_screen.dart` | ✅ | 
| `tleO` / `tleOpen` | Timeline Editor (Kun jadvali, blocks, catalog) | `block-07.js` | `lib/features/timeline_editor/timeline_editor_screen.dart` | ✅ | 
| `rov` / `aov` / `bov` | Repeat, Activity, Block edit overlays | `block-01.js`, `block-07.js` | `lib/features/timeline_editor/block_activity_dialogs.dart` | ✅ | 
| `hmO` / `hmOpen` | Minimalist Launcher HOME mode, folders, wallpaper | `block-05.js` | `lib/features/launcher/launcher_screen.dart` | ✅ | 
| `vaultShow` / `recentUI` | Yashirin ombor (20s home-icon hold, media vault) | `index.html` (#10), `block-06.js` | `lib/features/vault/vault_screen.dart` | ✅ | 
| `pgv` / `closePg` | Settings sub-pages (Notifs, Blocker, Sounds, Backup) | `block-01.js` | `lib/features/settings/settings_subpage.dart` | ✅ | 
| `dlO` / `mtO` | Daloil & Mutolaa reader overlays | `index.html` (#14) | `lib/features/library/reader_overlay.dart` | ✅ | 
| `toast` | Toast banner notifications | `block-01.js` | `lib/core/widgets/app_toast.dart` | ✅ | 

## 4. Settings & Preferences

| Setting | Storage / Native Sync | Target Dart File | Status | 
| ----- | ----- | ----- | ----- | 
| Theme (`light` / `dark` / `auto`, `dk` 19:00, `lt` 06:00) | `tracker-prefs` | `lib/features/settings/settings_screen.dart` | ✅ | 
| Language (`uz` / `en` / `ru` / `tr`) | `tracker-prefs` | `lib/features/settings/settings_screen.dart` | ✅ | 
| Sound & Vibration toggles | `tracker-prefs` | `lib/features/settings/settings_screen.dart` | ✅ | 
| Google Sign-in & Drive Auto-Sync (`gsync`) | `g-email`, `g-name`, `gAuth` | `lib/features/settings/backup_sync_section.dart` | ✅ | 
| Restore from Backup (Drive `appDataFolder` / JSON / Legacy LS) | `memRestoreUI` | `lib/features/settings/restore_flow_screen.dart` | ✅ | 
| PIN / Password change & Biometric toggle | `bioAvail`, `bioAuth` | `lib/features/settings/security_settings.dart` | ✅ | 
| Notification Settings, Custom Sound Pick/Preview/Clear | `notifSync`, `soundCfg`, `soundPick` | `lib/features/notifications/notif_settings_screen.dart` | ✅ | 
| Lock Screen Widget (`setLockScr`, `lockScrTest`) | `NativeApi` | `lib/features/settings/widget_settings.dart` | ✅ | 
| Keep-Alive Foreground Service (`setKeep`) | `NativeApi` | `lib/features/settings/widget_settings.dart` | ✅ | 
| Floating Helper Button (`astSet`, `astVis`) | `NativeApi` | `lib/features/settings/widget_settings.dart` | ✅ | 
| "Alloh bor" Content Blocker (`alEnable`, `alWords`, `sxCfgSet`, `schedSave`) | `NativeApi` | `lib/features/settings/blocker_settings_screen.dart` | ✅ | 
| Minimalist Launcher Mode (`homeSet`, `setWall`, `hmWidApply`) | `NativeApi`, `hm-bg` | `lib/features/launcher/launcher_settings_screen.dart` | ✅ | 
| App Color Themes (independent of light/dark) | `fkO` / `tracker-prefs` | `lib/features/store/store_overlay.dart` | ✅ | 

## 5. CSS Design Tokens & Components (`index.html` `<style>` × 43)

* **50 CSS Variables extracted:** `--bg`, `--card`, `--tx`, `--mu`, `--mut`, `--ac`, `--onac`, `--bd`, `--pg`, `--r`, `--rd`, `--fg`, `--font`, `--gold`, `--hi`, `--tk`, `--tk2`, `--swb`, `--c`, `--cb`, `--cbd`, `--cbl`, `--chl`, `--ck`, `--cm`, `--cmn`, `--cmsh`, `--csh`, `--ct`, `--dw-bg`, `--dw-ft`, `--dw-ic`, `--dw-tx`, `--hmPat`, `--k-bg`, `--k-dot`, `--k-err`, `--k-gold`, `--k-inv`, `--k-key`, `--k-keyh`, `--k-ln`, `--k-mu`, `--k-pill`, `--k-tx`, `--wbd`, `--wic`, `--wsel`, `--wsh`, `--wt`.

* **Performance Rule:** Replace any CSS `backdrop-filter: blur(...)` with solid translucent colors (`Color.withValues(alpha: ...)`), zero `BackdropFilter` widgets.

* **Target:** `lib/app/theme/app_tokens.dart` + `lib/app/theme/app_theme.dart`. Status: ✅

## 6. JS Modules & Monkey-Patch Resolution

| Source File | Key Functions / Responsibilities | Effective Overrides | Target Dart Module | Status | 
| ----- | ----- | ----- | ----- | ----- | 
| `index.html` inline | `handleBack` / `nativeBack`, `showTab` / `openApp` / `backApp`, `lib*` (Mutolaa), `clc*` (Calculator), `nt*` (Eslatmalar), `exp*` (Eksport), `fk*` (Fokus shop/badges/chars), `qScene`, `nd*` (Islands/Garden), `vaultShow` | `paintNav` -> `block-04.js`; `renderApps` -> `block-05.js`; `lkSync` -> `block-05.js`; `ML_FB` -> `promo.js` | `router.dart`, `back_handler.dart`, feature modules | ✅ | 
| `block-01.js` (2418 lines) | Core state `S`, `lsSnap`, `P` prefs, `showTab`, `render` tasks, `addDate`, `renderTb` / `renderGrid`, `gSync` Drive `appDataFolder`, `nativeInit`, `permGate`, `showLock`, `bioStart`, `applyTheme`, `rtHtml` | `cellEdit`, `cellHTML`, `footHTML`, `paintWin`, `renderGrid` overridden by `block-04.js`; `saveNow` overridden by `block-06.js` | `app_db.dart`, `prefs_store.dart`, `drive_sync.dart`, `tasks/`, `tables/` | ✅ | 
| `block-02.js` (279 lines) | 40-day tracker (`f40*`, `drawC`, `drawG`, `drawNav`, `drawSum`, `f4chk`, `f4snap`, silhouette rotation) | — | `lib/features/forty_days/` | ✅ | 
| `block-03.js` (1057 lines) | Rich text (`rtHtml`), Sunnat (`sn*`), Qur’on (`qr*`), Tazkiyatun (`tn*`), Mujoohadat (`mj*`), Iymon (`imn*`), Islom (`isl*`), Ehson (`eh*`) | — | `lib/features/mini_apps/`, `rich_text_editor.dart` | ✅ | 
| `block-04.js` (370 lines) | **Authoritative Grid Engine:** virtualized cell rendering, range selection (`gsBegin`, `dragTo`, `extendTo`), copy/paste (`gsCopy`, `gsPaste`), fill color (`gsColor`), undo (`gsUndo`), infinite rows (`gsAddN`), formulas (`fxParse`, `fxEv`), column editor (`CX`, `colDlg`), graph (`gsGraph`) | Overrides `block-01.js` grid functions | `lib/features/tables/` | ✅ | 
| `block-05.js` (468 lines) | Minimalist launcher (`hm*`, `APK`, `folderSheet`, `applyBg`), `renderApps`, `lkSync`, `hmWidApply` (Timeline widget sync) | Overrides `renderApps`, `lkSync` | `lib/features/launcher/`, `apps_screen.dart` | ✅ | 
| `block-06.js` (143 lines) | Enhanced Storage v2 (`memSnap`, `memMerge`, `memRestore`, `vault*` Drive & native vault, `recentUI`, `saveNow`) | Overrides `saveNow`, `__gQuiet` | `lib/core/storage/`, `lib/features/vault/` | ✅ | 
| `block-07.js` (334 lines) | **Authoritative Timeline & Prayer Ordering:** `tle*`, `fajrNow`, `occurs`, `rpOf`, book catalog (`catHTML`), prayer-based blocks (Bomdoddan avval -> Bomdod -> Peshin -> Asr -> Shom -> Xufton -> Xuftondan so'ng) | — | `lib/features/timeline_editor/`, `lib/features/home/` | ✅ | 
| `promo.js` (201 lines) | Firebase Auth + Firestore REST promo codes & admin panel (`mlPromo`, `applyReward`, `enc`/`dec`) | Overrides `ML_FB` | `lib/features/promo/` | ✅ | 

## 7. `localStorage` Keys & Data Compatibility

| Key | Purpose | Target Storage | Status | 
| ----- | ----- | ----- | ----- | 
| `tracker-prefs` | Theme (`auto`/`light`/`dark`), `dk`, `lt`, `sound`, `vibe`, `gsync`, `lang` | `prefs_store.dart` | ✅ | 
| `tracker-nav`, `tracker-app`, `tracker-tr` | Last active tab / mini-app | `prefs_store.dart` | ✅ | 
| `tracker-noauth`, `perm-gate` | First-run onboarding completion flags | `prefs_store.dart` | ✅ | 
| `tracker-f40c`, `tracker-f40g`, `tracker-f40n`, `tracker-f40p`, `tracker-hov` | 40-day tracker state & history | `app_db.dart` | ✅ | 
| `sanalar-gz` | Spreadsheet grid zoom level | `prefs_store.dart` | ✅ | 
| `vault-del` | Vault deletion tombstones | `prefs_store.dart` | ✅ | 
| `hm-bg` | Launcher background / wallpaper state | `prefs_store.dart` | ✅ | 
| `nd-char`, `nd-v1` | Fokus mascot character & island state | `app_db.dart` | ✅ | 
| `g-email`, `g-name`, `g-cname`, `g-d` | Google account metadata & Drive sync state | `prefs_store.dart` | ✅ | 
| Main JSON Snapshot (`lsSnap`) | Tasks, tables (`cols`, `rows`, `r.v[colId]`, `cfg`), dates, zikr, journals, timeline | `app_db.dart` + `migration_service.dart` | ✅ | 

## 8. Native Android Classes (`_native/*.java` -> Kotlin)

| Java Class | Role | Target Kotlin File (`uz.sanalar.app`) | Status | 
| ----- | ----- | ----- | ----- | 
| `MainActivity.java` | Entry activity, WebView/Flutter host, `HOME` launcher, cutout, back contract | `MainActivity.kt` | ✅ | 
| `NativeApi.java` | 82 `@JavascriptInterface` methods | `NativeApi.kt` + `MethodChannel` | ✅ | 
| `CrashApp.java` / `CrashActivity.java` | Global uncaught exception logger & crash screen | `CrashApp.kt`, `CrashActivity.kt` | ✅ | 
| `GAuth.java` | Google Sign-In (`drive.appdata`, `userinfo.email`) | `GAuth.kt` | ✅ | 
| `Store.java` | Native SharedPreferences/file store for alarms, widgets, blocker | `Store.kt` | ✅ | 
| `Notif.java` / `NotifReceiver.java` / `BootReceiver.java` | Exact alarms (`AlarmManager`), app icon, no-snooze "Maxsus", boot reschedule | `Notif.kt`, `NotifReceiver.kt`, `BootReceiver.kt` | ✅ | 
| `Live.java` | Promoted / live ongoing notification (`live_big.xml`, `live_small.xml`) | `Live.kt` | ✅ | 
| `SndPreview.java` | Notification sound preview player | `SndPreview.kt` | ✅ | 
| `KeepService.java` | Foreground keep-alive service (`FOREGROUND_SERVICE_SPECIAL_USE`) | `KeepService.kt` | ✅ | 
| `LockService.java` / `LockScreenActivity.kt` | Full-screen lock-screen timeline & unlock/tick while locked | `LockService.kt`, `LockScreenActivity.kt` | ✅ | 
| `TimelineWidget.java` / `TimelineService.java` | Scrollable Timeline home widget + task ticking (`widget_timeline.xml`) | `TimelineWidget.kt`, `TimelineService.kt` | ✅ | 
| `TrackerWidget.java` | 40-day / Tracker home widget (`widget_tracker.xml`) | `TrackerWidget.kt` | ✅ | 
| `FloatBtn.java` | System overlay floating helper button & expandable menu | `FloatBtn.kt` | ✅ | 
| `PermGate.java` | Native permission check & request helper | `PermGate.kt` | ✅ | 
| `Blk.java` / `BlkService.java` | Accessibility service content blocker ("Alloh bor") + force-stop/home | `Blk.kt`, `BlkService.kt` | ✅ | 
| `NotifFilter.java` | Notification listener filter | `NotifFilter.kt` | ✅ | 
| `Filtr.java` / `Site.java` | DNS/VPN & domain/word filter | `Filtr.kt`, `Site.kt` | ✅ | 
| `Sess.java` | Blocker session & release timer | `Sess.kt` | ✅ | 
| `AskActivity.java` / `BlockActivity.java` | Blocker prompt & block overlay activities | `AskActivity.kt`, `BlockActivity.kt` | ✅ | 
| `res/*` (39 files) + `inject.py` | Layouts, `tl_*` drawables, `ic_stat`, `lk_bg.jpg`, XML configs, Manifest | `android/app/src/main/res/` & `AndroidManifest.xml` | ✅ | 

## 9. Native Bridge Methods (`NativeApi.java`, 82 Methods -> `MethodChannel`)

| Group | Methods | Target Channel Handler | Status | 
| ----- | ----- | ----- | ----- | 
| Permissions & System | `permState`, `perm`, `a11yOn`, `winBg`, `bar`, `exitApp`, `openSite`, `bioAvail`, `bioAuth` | `NativeApi.kt` | ✅ | 
| Notifications & Sound | `notifSync`, `notifTest`, `notifSettings`, `liveSync`, `soundCfg`, `soundInfo`, `soundPick`, `soundClear`, `soundPreview` | `NativeApi.kt` | ✅ | 
| Timeline & Lock Screen | `tlSync`, `tlQueue`, `setLockScr`, `getLockScr`, `lockScrTest`, `setKeep`, `getKeep`, `unlockNow` | `NativeApi.kt` | ✅ | 
| Launcher & Apps | `isHome`, `homeDefault`, `homeSet`, `launchApp`, `appInfo`, `appIcon`, `blkApps`, `setWall`, `shortcuts`, `startShortcut`, `lockScreen`, `openSysLauncher`, `recents` | `NativeApi.kt` | ✅ | 
| Content Blocker ("Alloh bor") | `blkState`, `blkTexts`, `blkRelease`, `relLockStart`, `relLockLeft`, `blkOpenA11y`, `alGet`, `alEnable`, `alRequestOff`, `alCancelOff`, `alOff`, `alWords`, `sxCfgGet`, `sxCfgSet`, `sxState`, `sxAsk`, `sxBlock`, `sxUnblock`, `sxBlocks`, `schedGet`, `schedSave`, `nfLog`, `nfClear`, `nfOpenSettings` | `NativeApi.kt` | ✅ | 
| Floating Button | `astGet`, `astSet`, `astNative`, `astVis`, `astTake` | `NativeApi.kt` | ✅ | 
| Storage, Vault & Google | `recentPerm`, `recentFiles`, `readMedia`, `vaultPut`, `vaultList`, `vaultMeta`, `vaultRead`, `vaultDel`, `saveState`, `loadState`, `saveDocBackup`, `saveVaultFile`, `gAuth`, `gPick` | `NativeApi.kt` | ✅ | 

## 10. Reference Screenshots (`reference/`)

Captured via headless Chromium 156 with `window.AndroidAlarm` stub across **2 viewports (`360x800`, `412x915`) × 2 themes (`light`, `dark`) × 28 screens = 112 PNGs**:

* `01_home`, `02_tasks`, `03_focus`, `04_stats`, `05_f40`, `06_drawer`, `07_settings`, `08_eslatmalar`, `09_zikr`, `10_dates`, `11_tables_list`, `12_tables_grid`, `13_acts_today`, `14_mut_daloil`, `15_lib_mutolaa`, `16_calculator`, `17_shop`, `18_badges`, `19_chars`, `20_sunnat`, `21_quron`, `22_tazkiyatun`, `23_mujoohadat`, `24_iymon`, `25_islom`, `26_ehson`, `27_export`, `28_lock`.
