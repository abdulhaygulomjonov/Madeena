# Maxfiylik siyosati (shablon, nashr oldidan yuridik tekshiruv kerak)

**Ilova:** Madeena. **Aloqa:** abdulkhay.gulomjonov@gmail.com.

1. **Mehmon rejimi va qurilmada saqlanadigan ma'lumotlar:** ilova akkauntsiz to'liq ishlaydi.
   Vazifalar, eslatmalar, kun jadvali, jadvallar, fokus tarixi, zikr sanagichi va sozlamalar
   telefonda saqlanadi. **PIN qulfi faqat tuzlangan xesh ko'rinishida telefonda qoladi va hech qachon
   bulutga yuborilmaydi.**
2. **Google bilan kirish va bulut sinxroni (ixtiyoriy — C variant):** foydalanuvchi o'z ixtiyori
   bilan Google akkaunt bog'lasa:
   - **Cloud Firestore (`users/{uid}/...`):** vazifalar, jadvallar, muhim sanalar, kun jadvali,
     eslatmalar, fokus/zikr sanagichlari, sozlamalar va siqilgan profil rasmi boshqa qurilmada tiklash va oflayn/onlayn
     sinxronlash uchun faqat shu foydalanuvchiga tegishli himoyalangan bo'limda saqlanadi.
   - **Google Drive:** ilovaning joriy versiyasi Google Drive'dan foydalanmaydi va Drive ruxsatini
     so'ramaydi. Eski versiyalar yaratgan zaxira fayli Drive'da qolgan bo'lishi mumkin.
   - Akkauntdan chiqish telefondagi ma'lumotlarni o'chirmaydi.
3. **Promo kodlar (Firebase):** kod tekshirilganda email va kod ma'lumoti Firebase'ga yuboriladi.
4. **Xatolik hisobotlari:** kutilmagan xatoda ilova versiyasi, platforma va xato matni
   (fayl yo'llari qisqartirilgan) Firebase'ga yuboriladi. Xato matniga shaxsiy ma'lumot qo'shilmasligiga
   harakat qilinadi, lekin bu to'liq kafolatlanmaydi.
5. **Maxsus ruxsatlar:** yordamchi tugma (accessibility) ekran mazmunini o'qimaydi va yig'maydi;
   ilovalar ro'yxati faqat tugmadan ilova ochish uchun ishlatiladi.
6. **Uchinchi tomonga berish:** reklama yoki ma'lumot sotish yo'q.
7. **O'chirish:** Sozlamalar → **"Akkauntni o'chirish"** orqali bulutdagi `users/{uid}/...`
   ma'lumotlaringiz, promo yozuvlardagi email va Firebase akkauntingiz
   o'chiriladi. Telefondagi ma'lumotlar qoladi. Eski versiyalardan Google Drive'da qolgan zaxirani
   ilova o'chirmaydi: uni Google Drive → Sozlamalar → Ilovalarni boshqarish bo'limida o'zingiz o'chirasiz.
