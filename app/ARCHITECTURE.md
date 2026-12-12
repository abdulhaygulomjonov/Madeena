# Arxitektura

```
lib/
  app/        tema, router, lokalizatsiya (StringsUz, UiStr)
  core/       storage (UnifiedStore, AppDb), cloud (Drive), security (PIN), native_bridge
  features/   home, tasks, focus, timeblock, tables, notes, calendar, ...
android/.../kotlin/uz/sanalar/app/   vidjetlar, qulf ekrani, bildirishnomalar, yordamchi tugma
```

- **Holat:** Riverpod (global), `setState` (faqat mahalliy UI).
- **Saqlash:** `UnifiedStore` bitta JSON "envelope" (asl veb-ilova formati bilan mos) + `PrefsStore`.
  Bir vaqtdagi yuklash bitta `Future` orqali (single-flight).
- **Katta ekranlar `part` fayllarga bo'lingan** (`focus_*`, `time_block_*`, `original_grid_*`).
  `part of` fayllar import e'lon qilmaydi; importlar asosiy faylda turadi.
- **Matnlar:** `StringsUz` (qo'lda) va `UiStr` (ajratilgan). Yangi matnni ekranga qattiq yozmang.
- **Xatolar:** `catch (_) {}` taqiqlangan; `AppLog.error` ishlating (test bilan himoyalangan).
- **Chegara:** bitta Dart fayl 1000 qatordan oshmasin (`test/architecture_test.dart`).
