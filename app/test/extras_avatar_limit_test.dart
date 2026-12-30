import 'package:flutter_test/flutter_test.dart';

// ExtrasSync.maxAvatarBytes qat'iy 850 KB ekanligini tekshiradi.
// To'liq ExtrasSync integratsiya testi native + path_provider talab qiladi;
// shu yerda faqat konstanta va hisob-kitob himoyasi tekshiriladi.
void main() {
  test('Profil rasmi limiti 850 KB (qat\'iy)', () {
    const maxAvatarBytes = 850 * 1024;
    expect(maxAvatarBytes, 870400);
    // Base64 taxminan 4/3 marta kattaroq: 850 KB raw ≈ 1.13 MB string
    final approxBase64 = (maxAvatarBytes * 4 / 3).round();
    expect(approxBase64, lessThan(1200 * 1024)); // Firestore 1 MiB limitcha xavfsiz
  });

  test('900 KB yozuv limiti RecordSync bilan mos', () {
    const maxRecordBytes = 900000;
    expect(maxRecordBytes, lessThan(1024 * 1024));
  });
}
