<!-- Last synced with docs/privacy.html: 2027-01-02 -->

# Play Console — Data safety javoblari (Madeena)

## Qisqa javoblar

### Ma'lumot yig'iladimi?
Ha — faqat foydalanuvchi akkaunti va ilova ma'lumotlari.

### Qanday ma'lumotlar
| Tur | Misollar | Maqsad | Majburiy? |
|-----|----------|--------|-----------|
| Personal info | Email, ism (Google Sign-In) | Akkaunt, sinxron | Ha (sinxron uchun) |
| Crash logs | Xato matni, ilova versiyasi, platforma | Barqarorlik | Yo'q (o'chirish mumkin) |
| App activity | Vazifa, jadval, eslatma, sana | Ilova funksiyasi | Ha |
| Photos and videos | Profil rasmi (ixtiyoriy) | Profil | Yo'q |
| Device IDs | Qurilma identifikatori (sinxron) | Konflikt/qurilma farqi | Ha (texnik) |
| Device or other IDs / integrity | Play Integrity (App Check) | Xavfsizlik, firibgarlikning oldini olish | Ha |

### Uchinchi tomonlarga ulashiladimi?
- **Google Firebase / Firestore** — sinxron va autentifikatsiya
- **Google Sign-In** — kirish

Boshqa reklama yoki analitika tarmoqlariga **ulashilmaydi** (agar qo'shilmagan bo'lsa).

### Shifrlanganmi?
Ha — transitda HTTPS/TLS.

### Foydalanuvchi o'chira oladimi?
Ha — Sozlamalar → Akkauntni o'chirish.  
Bulutdagi `users/{uid}` o'chiriladi. Lokal nusxa qolishi mumkin (qayta o'rnatishda tiklash uchun).

### Bolalar / sensitive
Ilova bolalar uchun maxsus mo'ljallanmagan. Sensitive permissions faqat kerakli (bildirishnoma, biometrik, overlay — funksiya uchun).

## Play Console formasi uchun qisqa matn (EN)
- Data collected: Email address, Name, User-generated content (tasks, tables, notes), Photos (optional profile)
- Purpose: App functionality, Account management
- Shared: With Google (Firebase/Firestore, Sign-In) for sync and auth
- Encryption in transit: Yes
- Deletion: In-app account deletion + support URL
