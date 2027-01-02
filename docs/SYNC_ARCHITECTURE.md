# Sinxron arxitekturasi

Mehmon rejimi to‘liq ishlaydi; Google akkaunt ixtiyoriy. Lokal JSON fayl (`UnifiedStore`) asosiy manba.
Firestore REST v1 ishlatiladi (Firebase SDK yo‘q), Google Drive ishlatilmaydi.

## Sikl (`CloudSyncService` → `RecordSync`)
Ishga tushganda (8 soniyadan keyin), har 15 daqiqada, lokal o‘zgarishdan 0,1 soniya keyin, ilovadan chiqishda va qaytishda:
1. Har kolleksiyadan oxirgi kursordan keyin o‘zgargan yozuvlar olinadi (`updatedAt`, server vaqti).
2. Oxirgi kelishilgan holat (`sync_shadow.json`) asosida uch tomonlama birlashtiriladi (`record_merge.dart`).
3. Lokal o‘zgarishlar `SyncOutbox` navbatiga yoziladi va yuboriladi.

## Ma’lumot sxemasi
`users/{uid}/{collection}/{docId}`: `tasks`, `tables`, `dates`, `timeline`, `blocks`, `memos`, `prefs`, `meta`, `counters`.
Jadval qatorlari alohida yozuv. Maydonlar `firestore.rules` dagi `validUserSyncDoc` bilan tekshiriladi.
Qaysi ma’lumot qayerga ketishi: [DATA_COVERAGE.md](DATA_COVERAGE.md).

## Ziddiyat va o‘chirish
- O‘chirish (tombstone) ustun.
- Zikr: har qurilma `counters/zk_<deviceId>` ga o‘z hissasini yozadi, jami = yig‘indi.
- Akkauntni o‘chirish `users/{uid}` ostidagi hujjatlarni o‘chiradi.

## Xatolar
- Timeout yoki aloqa yo‘q: navbat to‘xtaydi, keyingi siklda davom etadi.
- Server bitta yozuvni rad etsa, qolganlari yuboriladi.
- Juda katta yozuv (~900 KB) yuborilmaydi va foydalanuvchiga xabar beriladi.

## Cheklovlar
- Yozuvlar `commit` paketlarida (200 tagacha) yuboriladi; paket rad etilsa (400/403), yozuvlar bittalab yuboriladi. Yozuvlar soni bo‘yicha Firestore kvotasi o‘zgarmaydi.
- O‘qish `(updatedAt, __name__)` kursori bilan sahifalanadi. Eski versiya paketlangan yozuvlarni sahifa chegarasida o‘tkazib yuborishi mumkin: barcha qurilmalar birga yangilanishi shart.
- Har sikl kamida 9 ta o‘qish so‘rovi; bepul kvotani kuzatib boring.
- Tombstone yozuvlar tozalanmaydi.
- Ilova yopiq paytda fon sinxroni yo‘q.
- Ikki qurilma bitta maydonni o‘zgartirsa, keyin sinxron qilgani qoladi.
- "Telefondagi" tanlovi bulutdagi ortiqcha yozuvlarni o‘chiradi.
