# Madeena — sinxron holati

Hech narsa hali kompilyatsiya yoki test qilinmagan (muhitda Flutter yo'q).
Tekshirish: GitHub Actions `Build APK` (analyze + test), qoidalar uchun
`docs/ci/firestore-rules.yml`.

## Yozilgan

- Mehmon rejimi, Google bilan kirish, barcha manbalar bo'yicha "telefon bo'sh" tekshiruvi.
- Firestore yozuvli sinxroni: ochilganda, har 2 daqiqada, ilovadan chiqishda va qaytishda.
- Uch tomonlama birlashtirish (`record_merge.dart`), tombstone, zikr sanagichi,
  yulduz sarfi/bonusining qo'shilishi.
- Yuborilmagan yoki rad etilgan yozuv boshqalarini to'xtatmaydi.
- Ziddiyat oynasi istalgan ekranda chiqadi; "Telefondagi" bulutga ham qo'llanadi.
- Akkauntni o'chirish Drive va Firestore'ni tozalaydi.

## Yozilmagan / cheklovlar

- Firestore uchun Android fon sinxroni (ilova yopiq paytda faqat Drive zaxirasi ketadi).
- Avatar va telefon (native) sozlamalari faqat Drive orqali, birinchi tiklashda keladi.
- Ikki qurilma aynan bitta maydonni o'zgartirsa, keyin sinxron qilgani qoladi.
- "Telefondagi" tanlovi bulutda ortiqcha yozuvlarni o'chiradi (boshqa qurilmalardan ham).
- `legacy_migrator.migrate`, `sync_merge.mergeRecord`, `counterDelta` ilovada ishlatilmaydi;
  `sync_engine_test.dart`dagi ayrim testlar faqat shularni tekshiradi.
