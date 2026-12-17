# Performance Guide & Measurement (`PERF.md`)

## Architecture Optimizations (vs. Capacitor WebView)
1. **Zero-flash startup:** Native Android 12+ SplashScreen (`values-v31/styles.xml`) + `windowBackground` (`#F5EADB` light / `#0C121E` dark) matches the first Flutter frame immediately.
2. **Zero `BackdropFilter` / blur passes:** Glass cards and the bottom navigation pill use solid translucent colors (`Color.withValues(alpha: ...)`), eliminating GPU offscreen `saveLayer` jank on 3 GB RAM devices.
3. **2-D Virtualized Grid (`TableView.builder`):** Only visible cells are laid out and painted for 1000+ rows × 20 columns, with `pinnedRowCount: 1` and `pinnedColumnCount: 1`.
4. **Atomic File Persistence (`UnifiedStore` + `original_import.dart`):** Active workspace data is serialized in a background `compute` isolate and written atomically (`.tmp` → `.bak` → `current.json`) with coalesced writes; `AppDb` (`sqflite`) is kept for legacy `kv_blobs` migration.
5. **Repaint isolation:** List cards and timeline rows are wrapped in `RepaintBoundary`.
6. **Cached Firestore Content (`ContentService`):** `DaloilScreen` and `HomeScreen` render cached `g-daloil-cache` / `g-hadiths-cache` immediately and only re-fetch when `content_meta/version` changes.
7. **Optimized Image Assets:** `assets/img/` WebP/PNG/JPEG assets are compressed (~13.9 MB vs ~18.5 MB) and small thumbnails use `cacheWidth`.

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

## Kod darajasidagi yaxshilanishlar (qurilmada o‘lchash kerak)
- Fokus taymeri: har soniyada faqat vaqt vidjetlari yangilanadi (`FocusStore.ticks`), butun ekran emas.
- `TasksScreen`: `CustomScrollView` + `SliverList.builder` orqali lazy quriladi.
- Release build: R8 `isMinifyEnabled` va `isShrinkResources` yoqilgan (`proguard-rules.pro`; `uz.sanalar.app.**` saqlanadi).
