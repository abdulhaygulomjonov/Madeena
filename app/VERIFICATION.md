# Tekshiruv ro‘yxati (2–3 ta haqiqiy Android telefonda qo‘lda sinov)

> 2027-01-01: egasi qo‘lda tekshirganini va hammasi yaxshi chiqqanini bildirdi (App Check qo‘shilishidan oldingi versiya).

Har bir release oldidan kamida **2–3 xil qurilmada** (masalan, Samsung One UI, Xiaomi HyperOS/MIUI, Pixel/Android 13–15) quyidagilar qo‘lda tekshiriladi:

## 1. Avtomatik tekshiruv (CI / lokal SDK)
- [ ] `flutter analyze --no-fatal-infos` xatosiz
- [ ] `flutter test --coverage` barcha testlar o‘tdi (`export_import_test.dart`, `release_config_test.dart`, `assets_test.dart`, `app_smoke_test.dart`)
- [ ] Release AAB / APK haqiqiy release kalit bilan imzolandi (`apksigner verify --print-certs`)

## 2. O‘rnatish ustidan yangilash (Upgrade in-place)
- [ ] Eski versiyada jadval, sana, vazifa, fokus daraxti va PIN yaratiladi
- [ ] Yangi versiya eski ilova ustiga o‘rnatiladi (`adb install -r` yoki Play Internal Testing)
- [ ] Eski ma’lumotlar yo‘qolmagan, `AppDb` migratsiyasi xatosiz o‘tgan, onboarding eski foydalanuvchiga chiqmaydi

## 3. Eksport / Import va Firestore sinxroni
- [ ] Sozlamalar → Zaxira nusxa olish: `.json` fayl yaratiladi, ichida PIN (`tracker-auth`) va email yo‘q
- [ ] Toza qurilmada import: jadval, sana, vazifa va sozlamalar tiklanadi, joriy PIN o‘zgarmaydi
- [ ] Toza qurilmada Google bilan kirilganda ma’lumotlar va profil rasmi Firestore’dan tiklanadi
- [ ] Boshqa Google akkauntga o‘tilganda tasdiq so‘raladi, ma’lumotlar jimgina aralashmaydi
- [ ] Promo kodlarni tiklash (`restoreRedemptions`) ishlaydi
- [ ] Akkaunt o‘chirilganda `users/{uid}` bo‘sh qoladi, telefondagi ma’lumot saqlanadi

## 4. PIN, Qulf ekrani va Vidjetlar
- [ ] Jadval, qator formasi yoki dialog ochiq paytda ilovadan 10+ soniyaga chiqib qaytilganda faqat qulf ekrani ko‘rinadi; "orqaga" ostidagi sahifani yopmaydi
- [ ] PINni o‘chirish va almashtirish joriy PINni so‘raydi
- [ ] PIN o‘rnatish, 10 soniya grace period, noto‘g‘ri PIN cheklovi va biometrik qulf ishlaydi
- [ ] 3x2 Timeline vidjeti va Tracker vidjeti bosh ekranda to‘g‘ri ko‘rinadi, belgilash ilovaga o‘tadi
- [ ] Qulflash ekrani vidjeti (`LockScreenActivity`) qulf ustida ochiladi va vazifani belgilash ishlaydi

## 5. Bildirishnomalar va Namoz vaqtlari
- [ ] Jonli namoz vaqti bildirishnomasi va aniq vaqtli eslatmalar (Doze / ekran o‘chiq holatda ham) vaqtida keladi
- [ ] Shahar o‘zgartirilganda barcha bildirishnomalar va vidjet darhol yangilanadi

## 6. Daloil ul-Xayrot, Hadislar va Offline rejim
- [ ] Internet bor paytda Daloil bo‘limlari (arabcha RTL `AmiriQuran` + tarjima) va Bosh sahifa hadisi Firestore’dan yuklanadi
- [ ] Internet o‘chirilganda (Airplane mode) ilova keshdan Daloil va hadisni ko‘rsatadi; kesh bo‘sh bo‘lsa tushunarli xabar va **Qayta urinish** tugmasi chiqadi
- [ ] Admin panelda (`docs/admin/index.html`) faqat admin kirib, qoralama/e’lon qilish, tartiblash va o‘chirish ishlaydi

## 7. Qulaylik (Accessibility) va Release xavfsizligi
- [ ] Tizim shrifti **1.3x** kattalashtirilganda asosiy ekranlarda overflow (`RenderFlex overflow`) yo‘q
- [ ] TalkBack yoqilganda navigatsiya, tugmalar va ikonkalarda o‘zbekcha izohlar o‘qiladi
- [ ] Release build’da xato oynasida stack trace va APK SHA-1 foydalanuvchiga ko‘rinmaydi
