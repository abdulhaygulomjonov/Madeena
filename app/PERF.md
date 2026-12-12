# Performance Guide & Measurement (`PERF.md`)

## Architecture Optimizations (vs. Capacitor WebView)
1. **Zero-flash startup:** Native Android 12+ SplashScreen (`values-v31/styles.xml`) + `windowBackground` (`#F5EADB` light / `#0C121E` dark) matches the first Flutter frame immediately.
2. **Zero `BackdropFilter` / blur passes:** Glass cards and the bottom navigation pill use solid translucent colors (`Color.withValues(alpha: ...)`), eliminating GPU offscreen `saveLayer` jank on 3 GB RAM devices (OPPO/Redmi class).
3. **2-D Virtualized Grid (`TableView.builder`):** Only visible cells are laid out and painted for 1000+ rows × 20 columns, with `pinnedRowCount: 1` and `pinnedColumnCount: 1`.
4. **Incremental SQLite writes (`AppDb`):** Edits persist only the changed task/row/note record (`upsertTableRow`, `upsertTask`) instead of re-serializing the full `localStorage` JSON blob on every tap.
5. **Repaint isolation:** List cards and timeline rows are wrapped in `RepaintBoundary`.

## How to Profile on a Low-End Device
```bash
flutter run --profile
```
1. Open **Flutter DevTools → Performance**.
2. Enable **Track Widget Builds** and **Render Thread** timeline.
3. Scroll `TasksScreen` (100+ tasks) and `TableGridScreen` (1000+ rows × 20 columns):
   - Target **UI thread frame time:** `< 8 ms` (60 fps budget = `16.6 ms`)
   - Target **Raster thread frame time:** `< 10 ms`
   - Target **Cold start to first frame:** `< 450 ms` (verified via `flutter run --profile --trace-startup`)

## Kod darajasidagi yaxshilanishlar (o'lchanmagan — qurilmada profil kerak)
- Fokus taymeri: har soniyada faqat vaqt vidjetlari yangilanadi (`FocusStore.ticks`), butun ekran emas.
- Seanslar ro'yxati, kunlik daqiqalar va jami daqiqa keshlanadi (`streak` endi O(kunlar)).
- `AppTheme.build` natijasi keshlanadi; avto-tema taymeri faqat rang almashganda qayta quradi.
- Drive sinxroni: profil rasmi keshlanadi, to'liq snapshot davriy taymerda daqiqada bir marta.
- Native vidjetga bir xil ma'lumot qayta yuborilmaydi; yordamchi tugma holati takror yuborilmaydi.
- Ishga tushirishda og'ir ishlar (fayl o'qish, eslatmalar) birinchi kadrdan keyin boshlanadi.
- Kichik ko'rsatiladigan rasmlar `cacheWidth` bilan dekodlanadi.
- `TasksScreen`: vazifalar ro'yxati `CustomScrollView` + `SliverList.builder` orqali lazy quriladi (avval barcha vazifalar bir yo'la qurilardi). Tekshirilmagan: Flutter SDK bilan kompilyatsiya qilinmagan.

Yuqoridagi maqsadlar (UI < 8 ms, raster < 10 ms, start < 450 ms) hali qurilmada tasdiqlanmagan.
- Release build: R8 `minify` va `shrinkResources` yoqildi (`proguard-rules.pro`; `uz.sanalar.app.**` saqlanadi). Tekshirilmagan: release APK da vidjet, qulf ekrani, bildirishnoma va Google kirish qo'lda sinab ko'rilishi shart.
- Jadval nusxasi (`dup`): JSON nusxalash `compute` orqali alohida oqimda bajariladi.
- `focus_screen.dart` `part` fayllarga bo'lindi (1314 → 749 qator + 4 ta fayl); mantiq o'zgarmagan.

Barcha yuqoridagilar Flutter SDK siz yozilgan; `flutter analyze`, `flutter test` va qurilmada profil hali bajarilmagan.
