# MuslimLifestyle — performance audit va optimallashtirish (v4)

## Bajarilgan optimallashtirishlar

### 1. HTML yuklanishi va xotira
- HTML ichidagi 34 ta data-URI rasm tashqi fayllarga chiqarildi; takroriy rasmlar SHA-256 bo‘yicha deduplikatsiya qilindi.
- HTML hajmi 2,143,214 baytdan 375,082 baytga tushdi (82.5% kamayish).
- 34 ta noyob rasm aktivlari jami 751,713 bayt; ular endi HTML/JS matnini parse qilishni band qilmaydi va kerak bo‘lganda URL orqali yuklanadi.
- 7 ta 20 KB dan katta executable inline script alohida JS fayllarga ajratildi. Ular DOM tartibida, parser-blocking klassik script sifatida qoldirildi; shu sababli bajarilish tartibi saqlanadi va fayllar keshlanishi mumkin.
- `window.NDIMG` va `APP_ICON` rasm manbalari endi tashqi aktiv URL lariga ishora qiladi.

### 2. Keraksiz dastlabki yuklanish
- Qalb animatsiyasining 12 ta kadrini ilova ishga tushishi bilanoq majburiy preload qiladigan sikl olib tashlandi. Kadrlar sahna DOM ga qo‘shilganda yuklanadi.

### 3. Offline va deploy mosligi
- Service Worker cache versiyasi `ml-v4` ga ko‘tarildi. Yangi JS va rasm fayllari precache ro‘yxatiga kiritildi; oldingi `ml-*` cache versiyalari aktivatsiyada tozalanadi.
- GitHub Pages va Android APK build workflowlariga `assets/` papkasini nusxalash qo‘shildi. Android paketiga `sw.js` va `privacy.html` ham kiritiladi, shunda service worker precache jarayoni to‘liq ishlashi mumkin.
- Dinamik API javoblari keshlanmaydi; navigatsiya network-first, statik aktivlar cache-first qoladi.

### 4. Oldingi bosqichdan saqlangan
- Android status/navigation bar va oynaning fon rangini tekshiruvchi pollinglar intervali qisqartirilgan chastotaga o‘tkazilgan, ilova fonda bo‘lganda ko‘pi to‘xtatiladi va foreground ga qaytganda qayta sinxronlanadi.
- Bosh sahifa soati faqat bosh sahifa faol va ilova foreground holatida bo‘lganda DOM ni yangilaydi; qaytishda darhol yangilanadi.
- Takroriy vazifalarni yangi kunga o‘tkazuvchi 30 soniyalik tekshiruv ilova fonda bo‘lganda ishlamaydi; foreground ga qaytishda mavjud visibility hodisasi darhol tekshiradi.
- Bosh sahifadagi Telegram belgisi `loading=lazy` va `decoding=async` bilan yuklanadi.

## Tekshiruvlar
- Barcha executable inline va ajratilgan JS fayllar `node --check` bilan tekshirildi.
- Service Worker `node --check` bilan tekshirildi.
- HTML parser barcha script/style elementlarini o‘qidi; scriptlar soni va tartibi saqlangan.
- Barcha ajratilgan rasmlar dekodlanishi va MIME/extension mosligi tekshirildi.
- GitHub Pages va Android build workflowlarida `assets/` nusxalanishi tekshirildi.

## O‘lchanmagan / qurilma sinovi talab qiladigan jihatlar
- Ushbu muhitda haqiqiy Android WebView FPS, RAM, CPU, sovuq start va batareya sarfini o‘lchash imkoni yo‘q.
- Google login, native alarm/notification, background/foreground, IndexedDB/Google Drive sync, offline first-run va har bir bo‘limni real qurilmada regression sinovdan o‘tkazish kerak.
- JS modullarining ichki algoritmlarini ko‘r-ko‘rona qayta yozish funksiyalarni buzishi mumkin; bu bosqichda ularning bajarilish tartibi va biznes logikasi o‘zgartirilmadi.
