# Changelog

## Unreleased
- Fokus: seans, vazifa, taymer va hamyon tipli modellarga o‘tdi (`core/models/focus.dart`); saqlash formati o‘zgarmagan.
- Map kalitlari `K` konstantalariga o‘tkazildi (`core/models/keys.dart`); saqlash formati o‘zgarmagan.
- Sinxron: yozuvlar paketlab yuboriladi; sahifalash hujjat kursori bilan; 400 tadan ortiq hujjatni o‘chirish paketlarga bo‘lindi. Barcha qurilmalar birga yangilanishi shart.
- Time block: faoliyat, blok va takrorlash uchun tipli modellar (`core/models/time_block.dart`).
- Tekshiruv: CI to‘liq o‘tdi; `VERIFICATION.md` ro‘yxati 2–3 ta Android telefonda qo‘lda tekshirildi (31.12.2026 holatiga).
- Xavfsizlik: PIN qulfi ochiq sahifa va dialoglar ustini ham yopadi; qulf paytida "orqaga" tugmasi hech narsani yopmaydi.
- Xavfsizlik: PINni o‘chirish/almashtirish joriy PINni so‘raydi.
- Sinxron: timeout yoki aloqa uzilsa, navbat darhol to‘xtaydi.
- Ishlatilmagan `sync_merge.dart` va faqat uni tekshirgan testlar olib tashlandi.
- Firestore qoidalari testi CI’ga ulandi.
- Sinxron: jadval qatorlari Firestore’da alohida yozuv bo‘ldi (katta jadval ham sig‘adi). Barcha qurilmalar birga yangilanishi shart.
- Yangi testlar (CI’da o‘tgan): vazifalar, kun jadvali muharriri, sanalar, eslatmalar, kalendar, statistika, sozlamalar, onboarding, PIN ekrani, Fokus, bildirishnoma servisi, jadval mantig'i va ekrani, Drive holati.
- `PLAY_STORE_PERMISSIONS.md`: ruxsat deklaratsiyasi matnlari.
- Rasm/video va xotira ruxsatlari, ishlatilmagan fayl funksiyasi olib tashlandi.
- Ilovada akkauntni o'chirish va `docs/delete-account.html` qo'shildi.
- target/compile SDK 36, minSdk 24, Flutter 3.35.7, AGP 8.11.1, Gradle 8.13, Kotlin 2.2.20.
- Batareya ruxsati olib tashlandi; accessibility tushuntirishi to'ldirildi.
- `.test` suffiksi haqiqatan olib tashlandi; release kalitsiz Gradle build to'xtaydi.
- `QUERY_ALL_PACKAGES` o'rniga `<queries>`; `firestore.rules`, `PLAY_STORE.md` qo'shildi.
- Belgili tugmalarga tooltip (ekran o'quvchi uchun); release sozlamalari testi.
- Release imzo majburiy (debug kalit faqat `ALLOW_DEBUG_SIGNING=true`), `.test` suffiks olib tashlandi.
- CI: haqiqiy 400/600/700 shrift vaznlari, qat'iy analyze, coverage, PR trigger, dependabot.
- 17 ta jim `catch (_)` endi `AppLog` ga yozadi; calculator kutilgan xatolarni loglamaydi.
- `time_block_view` (1302 -> 380) va `original_grid_screen` (1062 -> 889) `part` fayllarga bo'lindi.
- 210 ta qattiq yozilgan matn `UiStr` ga ko'chirildi (173 noyob matn).
- Yangi testlar: calculator widget, UiStr butunligi, arxitektura chegaralari, release sozlamalari.
- Hujjatlar: ARCHITECTURE, PRIVACY_POLICY, PLAY_STORE, VERIFICATION.
