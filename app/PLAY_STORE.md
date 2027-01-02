# Play Store: ruxsatlar va deklaratsiyalar

| Ruxsat / xizmat | Foydalanish maqsadi | Play Console talabi |
|---|---|---|
| Accessibility (`AssistService`) | Suzuvchi yordamchi tugma (Bosh ekran, Oxirgilar, Qulflash) va ixtiyoriy Zikr rejimi | Deklaratsiya + Prominent Disclosure + demo video |
| `SYSTEM_ALERT_WINDOW` | Boshqa ilovalar ustida suzuvchi tugma ko'rsatish | Ruxsat izohi va foydalanuvchi roziligi |
| `SCHEDULE_EXACT_ALARM` | Aniq vaqtli vazifa/namoz eslatmalari | Exact alarm justification |
| `FOREGROUND_SERVICE_SPECIAL_USE` | `KeepService` (eslatmalar) va `LockService` (qulf ekrani vidjeti) | Har bir subtype uchun aniq izoh |

## Prominent Disclosure (AccessibilityService)
> Madeena yordamchi tugmasi Bosh ekran, Oxirgilar, Ekranni qulflash amallari va ixtiyoriy Zikr rejimi (Ovoz+ 3 marta bosish) uchun Android Accessibility Service API dan foydalanadi. Xizmat ekrandagi matnni o'qimaydi va hech qanday ma'lumotni tashqariga yubormaydi.

## Demo video ssenariysi (60–90 soniya)
1. Ilovada Sozlamalar → Yordamchi tugma bo'limini oching.
2. Prominent Disclosure matnini ko'rsating va rozilik bering.
3. Android Accessibility sozlamalarida Madeena xizmatini yoqing.
4. Suzuvchi tugma orqali Bosh ekran / Ekranni qulflash amalini ko'rsating.
5. Zikr rejimi yoqilganda Ovoz+ 3 marta bosilishi qora zikr oynasini ochishini ko'rsating.

## Nashr oldi tekshiruv
- `docs/privacy.html` va `docs/delete-account.html` ochiq URL'da mavjudligi.
- Data safety formasi `docs/DATA_SAFETY_ANSWERS.md` bilan mosligi.
- Haqiqiy `release.jks` bilan imzolangan AAB yig'ilganligi.
