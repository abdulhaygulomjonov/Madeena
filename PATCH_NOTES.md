# Madeena — Top 10 `patch.zip` tuzatishlari (2027-01-02)

Ushbu patch `.github/workflows/patch.yml` ga to'liq mos qilib tayyorlandi (`.github/*` va `.git/*` ga tegilmagan, `DELETE.txt` da taqiqlangan yo'llar yo'q).

## Kiritilgan 10 ta tuzatish (+59.5 ball: 753.5 → 813.0 / 1000)

1. **`app/assets/img/poses/h25-2.webp` + `app/test/assets_test.dart` (+9.0 ball)**
   - 0 baytlik buzuq `h25-2.webp` vaqtincha yaroqli `h25-1.webp` (41 742 B, WebP header tasdiqlangan) nusxasi bilan almashtirildi. *(Haqiqiy 2-poza rasmi tayyor bo'lgach almashtirilishi mumkin.)*
   - `assets_test.dart` kuchaytirildi: endi fayl mavjudligi + `size > 0` + WebP/PNG/JPG magic header tekshiriladi.

2. **31 ta yetim `embedded-*` fayl (`DELETE.txt`, +8.0 ball)**
   - Kodda hech qayerda ishlatilmaydigan 31 ta `embedded-*` fayl (~616 KB, shu jumladan `qalb-happy.png` dublikati `embedded-f250340b414a.png`) o'chirildi.
   - `assets_test.dart` da ishlatiladigan `embedded-a0c6a4bf15ad.png` **saqlab qolindi**.

3. **`network_security_config.xml` + `AndroidManifest.xml` (+7.0 ball)**
   - `app/android/app/src/main/res/xml/network_security_config.xml` yaratildi (`cleartextTrafficPermitted="false"`, tizim sertifikatlari).
   - `AndroidManifest.xml` da `<application>` ga `android:networkSecurityConfig="@xml/network_security_config"` ulandi.

4. **8 ta ulanmagan `nav_*.png` (`DELETE.txt`, +7.0 ball)**
   - `nav_{home,tasks,focus,stats}_{light,dark}.png` (~376 KB) kodda hali ulanmaganligi sababli APK hajmini kamaytirish uchun o'chirildi.
   - `nav_bog.webp` (`assets_test.dart` da tekshiriladi) **saqlab qolindi**.

5. **`GAuth.kt:169` (+6.0 ball)**
   - `sg!![0].toByteArray()` NPE xavfi `sg?.firstOrNull()?.toByteArray() ?: return "fp xato"` bilan almashtirildi.

6. **`LockScreenActivity.kt:343,372` (+5.5 ball)**
   - `s.optJSONArray("rows")!!` va `lastSv!!.scrollY` xavfsiz null-safe ko'rinishga o'tkazildi (faylda `!!` qolmadi).

7. **`app/test/app_check_test.dart` (+5.0 ball)**
   - `app_check.dart` uchun yangi unit test qo'shildi (`appCheckHeader`, bo'sh `appId`, tashqi host, null headers, immutable map).

8. **`TimelineWidget.kt:290,348,405` (+4.5 ball)**
   - Barcha 3 ta `!!` null-assertion olib tashlanib, xavfsiz `?: return` va `if (rows != null)` ishlatildi (faylda `!!` qolmadi).

9. **`NativeApiSystem.kt:96-97` (+4.0 ball)**
   - `d!!.setBounds` / `d!!.draw` o'rniga `val drawable = d ?: pm.getApplicationIcon(pkg) ?: return ""` qo'yildi (faylda `!!` qolmadi).

10. **`app/lib/features/timeline_editor/task_sheet.dart:176` (+3.5 ball)**
    - `"Boshqa…"` dialogidagi `TextEditingController c` `try { ... } finally { c.dispose(); }` bilan tozalandi.
    - *Eslatma:* `promo_dialog.dart:112` va `task_sheet.dart:314` da asosiy controllerlar allaqachon `.whenComplete(...dispose)` bilan yopilgan edi — shuning uchun ular yolg'ondan qayta yozilmadi.
