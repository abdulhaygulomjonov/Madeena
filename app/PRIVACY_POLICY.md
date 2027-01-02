# Maxfiylik siyosati

**Kuchga kirgan sana:** 2027-01-01.

**Ilova:** Madeena. **Aloqa:** abdulkhay.gulomjonov@gmail.com.

1. **Mehmon rejimi va qurilmada saqlanadigan ma'lumotlar:** ilova akkauntsiz to'liq ishlaydi.
   Vazifalar, eslatmalar, kun jadvali, jadvallar, fokus tarixi, zikr sanagichi va sozlamalar
   telefonda saqlanadi. Telefoningizda Android zaxiralash yoqilgan bo'lsa, ilova ma'lumotlari va sozlamalari
   Google zaxirangizga ham tushishi mumkin. **PIN qulfi faqat tuzlangan xesh ko'rinishida telefonda qoladi va hech qachon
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
5. **Maxsus ruxsatlar:** Yordamchi tugma Android "Maxsus imkoniyatlar" (Accessibility) xizmati orqali ishlaydi va faqat siz yoqsangiz ishga tushadi. U:
   (a) boshqa ilovalar ustida tugmani ko‘rsatadi va Bosh ekran, Oxirgilar, Ekranni qulflash amallarini bajaradi;
   (b) ekranda oyna almashganini va ochilgan ilovaning paket nomini oladi, faqat tugma panelini yopish uchun;
   (c) qurilmaning tugma bosishlari hodisasini oladi (tugma filtrlash). Faqat Zikr rejimi yoqilganda "Ovozni oshirish" tugmasi sanaladi: 3 marta tez bosilsa qora zikr oynasi ochiladi yoki yopiladi, oyna ochiq paytida bu tugma ovozni o‘zgartirmaydi. Boshqa tugmalar o‘zgartirilmasdan o‘tkazib yuboriladi.
   Tugma bosishlari va ilova nomlari saqlanmaydi va hech qayerga yuborilmaydi; faqat zikr oynasida sanalgan zikr soni saqlanadi. Xizmat ekrandagi matnni o‘qimaydi. Xizmatni istalgan payt telefon sozlamalaridan o‘chirish mumkin.
   O‘rnatilgan ilovalar ro‘yxati faqat tugmadan ilova ochish uchun qurilmada ishlatiladi.
6. **Uchinchi tomonga berish:** reklama yoki ma'lumot sotish yo'q.
7. **O'chirish:** Sozlamalar → **"Akkauntni o'chirish"** orqali bulutdagi `users/{uid}/...`
   ma'lumotlaringiz, promo yozuvlardagi email va Firebase akkauntingiz
   o'chiriladi. Telefondagi ma'lumotlar qoladi. Eski versiyalardan Google Drive'da qolgan zaxirani
   ilova o'chirmaydi: uni Google Drive → Sozlamalar → Ilovalarni boshqarish bo'limida o'zingiz o'chirasiz.
8. **Ilova yaxlitligi:** Firebase App Check: Firebase’ga so‘rovlar haqiqiy ilovadan kelayotganini tekshirish uchun Google Play Integrity qurilma va ilova yaxlitligi haqidagi ma’lumotni Google’ga yuboradi.
9. **O‘zgarishlar:** siyosat yangilansa, shu sahifadagi sana o‘zgaradi.
