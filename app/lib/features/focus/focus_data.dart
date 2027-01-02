// Design palette exemption (#34): static Color(0x...) constants below define illustration/shop/garden palettes, not semantic UI theme tokens.
// Veb ilovadagi (index.html) Fokus bo'limi ma'lumotlari.
import '../../core/models/keys.dart';
import 'package:flutter/material.dart';

const kTreeNames = ['Hurmo palmasi', 'Zaytun', 'Anor', 'Anjir', 'Uzum', 'Sidra'];
const kTreeIds = ['hurmo', 'zaytun', 'anor', 'anjir', 'uzum', 'sidra'];

class Island {
  final String id, name, en;
  final double x, y, w; // personaj joyi (oyoqlari turgan nuqta va kengligi), orol rasmiga nisbatan (%); quruqlikda, ko'ldan tashqarida
  final Color water, c1, c2, onBtn;
  final int price;
  const Island(this.id, this.name, this.en, this.x, this.y, this.w, this.water,
      this.c1, this.c2, this.onBtn, this.price);
  String get image => 'assets/img/islands/$id.webp';
  String get thumb => 'assets/img/islands/$id-s.webp';
}

const kFocusIslands = <Island>[
  Island('gulzor', 'Bahoriy gulzor', 'Blossom', 40, 38, 18, Color(0xFF6EC8EB), Color(0xFF7BC24A), Color(0xFF3E8E3A), Color(0xFF0B1A0C), 0),
  Island('sukunat', 'Sehrli o’rmon', 'Enchanted Forest', 48, 36, 17, Color(0xFF78CDCD), Color(0xFF2FB5A0), Color(0xFF1B7F76), Color(0xFF031A18), 300),
  Island('samo', 'Kosmik', 'Cosmic', 62, 35, 18, Color(0xFF8278EB), Color(0xFF7C6CF0), Color(0xFF4B3FB8), Color(0xFFFFFFFF), 350),
  Island('chogh', 'Zarrin sharshara', 'Gilded Cascade', 40, 27, 18, Color(0xFFFFD778), Color(0xFFF2C14E), Color(0xFFC98A1B), Color(0xFF2A1A00), 400),
  Island('shimol', 'Qutb yog’dusi', 'Aurora', 42, 40, 18, Color(0xFF78E1E1), Color(0xFF3CD2C0), Color(0xFF2A7FB5), Color(0xFF031A22), 450),
  Island('pari', 'Parilar halqasi', 'Fairy Ring', 37, 33, 17, Color(0xFF7DBEE6), Color(0xFF7FB6F0), Color(0xFF5A7FD8), Color(0xFF071428), 450),
  Island('sakura', 'Sakura', 'Sakura', 34, 40, 18, Color(0xFFFFC3D7), Color(0xFFF4A6C4), Color(0xFFD9729B), Color(0xFF2A0A18), 500),
  Island('billur', 'Ametist', 'Amethyst', 41, 38, 18, Color(0xFF96D7EE), Color(0xFFB07CF0), Color(0xFF7A4CC4), Color(0xFFFFFFFF), 550),
  Island('asal', 'Oltin', 'Golden', 32, 33, 18, Color(0xFFFFCD46), Color(0xFFF0B63A), Color(0xFFD18A12), Color(0xFF2A1800), 600),
  Island('qirov', 'Muzlik', 'Glacier', 50, 33, 18, Color(0xFF96D7F0), Color(0xFFA9DCF2), Color(0xFF6FB3DA), Color(0xFF06202E), 600),
  Island('xazon', 'Kahrabo', 'Amber', 36, 37, 18, Color(0xFFA06937), Color(0xFFE0902E), Color(0xFFB4601A), Color(0xFF2A1100), 650),
  Island('yomgir', 'Yomg’irli', 'Rainfall', 39, 34, 18, Color(0xFF7DBEE1), Color(0xFF6FA8B8), Color(0xFF3F7585), Color(0xFF04161C), 700),
];

const kCostumes = [
  'Medalli', 'Bitiruvchi', 'Quloqchinli', 'Sehrgar', 'Kosmonavt', 'Qishki', 'Shoh',
  'Olim', 'Qahramon', 'Shifokor', 'Biznesmen', 'Beysbolka', 'Beret', 'Bayram qalpoqchasi',
  'Yurakli ko’zoynak', 'Yulduzli ko’zoynak', 'Kapalak galstuk', 'Somon shlyapa', 'Oshpaz',
  'Gul toji', 'Kovboy', 'Ryukzak', 'Qaroqchi', 'Baqa qalpoq', 'Xudi', 'Sviter',
  'Yomg’irpo’sh', 'Kichik nihol', 'Kitobxon', 'Oltin lavr', 'Yulduzli xalat',
];
const kCostumePrices = [0, 250, 250, 300, 350, 350, 400, 450, 500, 500, 600, 1500, 1500, 1500, 1500, 1500, 1500, 1800, 1800, 1800, 2000, 2000, 2200, 2200, 2500, 2500, 2500, 0, 0, 0, 0];
const kEarnHours = {K.h28: 10, K.h29: 50, K.h30: 100, K.h31: 500};
const kShopCostumes = 27;

class Decor {
  final String id, name;
  final int price;
  final bool pro;
  const Decor(this.id, this.name, this.price, [this.pro = false]);
}

const kDecor = <Decor>[
  Decor('d01', 'Kumgan', 400), Decor('d02', 'Anor savati', 400), Decor('d03', 'Lola gulzori', 450),
  Decor('d04', 'Kosa va xurmo', 450), Decor('d05', 'Choynak va piyolalar', 500), Decor('d06', 'Rishton guldoni', 500),
  Decor('d07', 'Fonus', 550), Decor('d08', 'Qush sadaqasi', 550), Decor('d09', 'Uxlayotgan mushuk', 600),
  Decor('d10', 'Sabil', 650), Decor('d11', 'Rehal va kitob', 700), Decor('d12', 'Janamoz', 700),
  Decor('d13', 'Chigir', 750), Decor('d14', 'Uzum shiyponi', 800), Decor('d15', 'Yog’och ko’prik', 800),
  Decor('d16', 'Tandir', 850), Decor('d17', 'Samovar', 850), Decor('d18', 'Astrolyabiya', 900),
  Decor('d19', 'Dasturxon', 900), Decor('d20', 'Hamak', 950), Decor('d21', 'Hovuz va favvora', 1000),
  Decor('d22', 'Ganch darvoza', 1100), Decor('d23', 'Hilol va yulduz', 1200), Decor('d24', 'Tapchan', 1300),
  Decor('d25', 'Gumbazli ayvon', 1500), Decor('d26', 'Nur favvorasi', 2000, true), Decor('d27', 'Tovus', 2500, true),
];

enum Metric { sessions, hours, streak, day }

class FocusBadge {
  final String name, hint, unit;
  final Metric metric;
  final int goal;
  const FocusBadge(this.name, this.hint, this.metric, this.goal, this.unit);
}

const kFocusBadges = <FocusBadge>[
  FocusBadge('Birinchi qadam', '1 ta fokus seansini tugating', Metric.sessions, 1, 'seans'),
  FocusBadge('Vaqt ustasi', 'Jami 5 soat fokus qiling', Metric.hours, 5, 'soat'),
  FocusBadge('Quyoshli seriya', '3 kun ketma-ket fokus qiling', Metric.streak, 3, 'kun'),
  FocusBadge('Oqimda', 'Bir kunda 2 soat fokus qiling', Metric.day, 2, 'soat'),
  FocusBadge('Parvoz', '7 kun ketma-ket fokus qiling', Metric.streak, 7, 'kun'),
  FocusBadge('Kitobxon', '25 ta seans tugating', Metric.sessions, 25, 'seans'),
  FocusBadge('G’olib', 'Jami 50 soat fokus qiling', Metric.hours, 50, 'soat'),
  FocusBadge('Olmos', 'Jami 100 soat fokus qiling', Metric.hours, 100, 'soat'),
  FocusBadge('Kosmos', 'Jami 200 soat fokus qiling', Metric.hours, 200, 'soat'),
];

/// Ilova rang temalari: (id, nomi, asosiy rang)
const kColorThemes = <(String, String, Color)>[
  ('amber', 'Amber', Color(0xFFF6BD41)),
  ('ocean', 'Ocean', Color(0xFF63B3ED)),
  ('forest', 'Forest', Color(0xFF78C257)),
  ('sunset', 'Sunset', Color(0xFFFB8C5B)),
  ('aurora', 'Aurora', Color(0xFFB79CED)),
  ('blossom', 'Blossom', Color(0xFFF4A5BA)),
  ('lagoon', 'Lagoon', Color(0xFF4FD1C5)),
  ('cocoa', 'Cocoa', Color(0xFFC6976B)),
  ('berry', 'Berry', Color(0xFFD66BD4)),
];

String treeAsset(int species, int stage) => 'assets/img/trees/${kTreeIds[species]}-$stage.webp';
String charAsset(String c) => 'assets/img/chars/$c.webp';
String poseAsset(String c, int pose) => 'assets/img/poses/$c-$pose.webp';

String fmtMinutes(int m) =>
    m >= 60 ? '${m ~/ 60} s${m % 60 == 0 ? '' : ' ${m % 60} daq'}' : '$m daq';
String mmss(int s) => '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

/// Soat bo'lsa h:mm:ss, aks holda mm:ss (sekundomer uchun).
String clock(int s) => s >= 3600 ? '${s ~/ 3600}:${mmss(s % 3600)}' : mmss(s);
