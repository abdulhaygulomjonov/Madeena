# Changelog

## Unreleased
- Yangi testlar (hali qurilmada ishga tushirilmagan): vazifalar, kun jadvali muharriri, sanalar, eslatmalar, kalendar, statistika, sozlamalar, onboarding, PIN ekrani, Fokus, bildirishnoma servisi, jadval mantig'i va ekrani, Drive holati.
- `PLAY_STORE_PERMISSIONS.md`: ruxsat deklaratsiyasi matnlari.
- Yangi **Profil** bo'limi (pastki menyuning oxirida): ball (XP), daraja (Boshlovchi → Sabrli → Mohir → Ustoz), kunlik maqsadli seriya (streak), bugun/hafta/oy grafigi, rekordlar va 29 ta yutuq.
- Do'stlar va umumiy reyting (`leaderboard/{uid}` Firestore, `firestore.rules` yangilandi — deploy qiling). Faqat laqab, daraja va ball ko'rinadi; ixtiyoriy qo'shilish, chiqishda yozuv o'chadi; akkaunt o'chirilganda ham o'chadi.
- Taymer seansi o'rtada bekor qilinsa jarima (−20 %, 1–30 ball), birinchi daqiqada jarimasiz; to'xtatish oynasida ko'rsatiladi.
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
