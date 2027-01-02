# Madeena — patch.zip #2 (2027-01-02)

Ushbu patch `Build APK #279` dan keyingi navbatdagi eng muhim xavfsizlik, barqarorlik, hajm va sifat tuzatishlarini o'z ichiga oladi (`.github/` ga tegilmagan).

## Kiritilgan o'zgarishlar (+39.0 ball)
1. **#8 (+6.0)** `app/firestore.rules` — `crash_reports.at == request.time` server vaqti bilan majburiy tekshiruvi.
2. **#33 (+3.0)** `app/firestore.rules` — `articles` kolleksiyasiga `resource.data.published == true || isAdmin()` cheklovi.
3. **#23 (+4.0)** `backup_rules.xml` & `data_extraction_rules.xml` — birxillashtirildi, `FlutterSharedPreferences.xml.tmp` va `gauth.xml` istisno qilindi.
4. **#34 (+3.0)** `GAuth.kt` — barcha 7 ta jim `catch (_: Throwable)` bloklari `catch (e: Exception) { Store.log(e) ... }` ga o'tkazildi.
5. **#30 (+3.0)** `analysis_options.yaml` — `dead_code` va `unused_import` `warning` darajasiga ko'tarildi (`google_auth_service.dart` dagi ishlatilmagan import tozalandi).
6. **#32 (+3.0)** `app/test/table_trash_test.dart` — savatcha saqlash, 30 kunlik filtrlash va tiklash uchun unit test qo'shildi.
7. **#35 (+2.5)** `splash_dark.png` → `splash_dark.webp` (hajm keskin qisqardi, eski PNG `DELETE.txt` da).
8. **#42 (+2.0)** `splash_light.png` → `splash_light.webp` (eski PNG `DELETE.txt` da, `splash_gate.dart` va `assets_test.dart` yangilandi).
9. **#37 (+2.5)** `FloatBtn.kt` — jim `catch` bloklariga `Store.log(e)` qo'shildi.
10. **#39 (+2.5)** `CrashApp.kt` — `Thread.sleep(800)` → `Thread.sleep(200)`.
11. **#44 (+2.0)** `TimelineWidget.kt` — jim `catch` bloklariga `Store.log(e)` qo'shildi.
12. **#45 (+2.0)** `NativeApiSystem.kt` — jim `catch` bloklariga `Store.log(e)` qo'shildi.
13. **#47 (+2.0)** `promo_dialog.dart` — status matnlari fayl ichidagi konstantalarga chiqarildi.
14. **#50 (+2.0)** `LockService.kt:37` — bloklovchi `.commit()` → `.apply()`.
15. **#51 (+1.5)** `ZikrVol.kt:67` — bloklovchi `.commit()` → `.apply()`.

*Eslatma:* `firestore.rules` o'zgarishlari jonli bazada kuchga kirishi uchun keyinroq `firebase deploy --only firestore:rules` bajarish kifoya.


> Canonical detailed changelog: `app/PATCH_NOTES.md`.
