/// Umm al-Qura (tabular-civil calibrated) Hijriy taqvim konvertori.
class HijriDate {
  final int year;
  final int month;
  final int day;

  const HijriDate(this.year, this.month, this.day);

  static const List<String> monthNamesUz = [
    'Muharram',
    'Safar',
    'Rabiul-avval',
    'Rabiul-oxir',
    'Jumodul-avval',
    'Jumodul-oxir',
    'Rajab',
    'Sha’bon',
    'Ramazon',
    'Shavvol',
    'Zulqa’da',
    'Zulhijja',
  ];

  String formatUz() => '$day-${monthNamesUz[(month - 1).clamp(0, 11)]}, $year h.';

  static HijriDate fromGregorian(DateTime g) {
    final d = g.day;
    final m = g.month;
    final y = g.year;
    final jd = ((1461 * (y + 4800 + ((m - 14) ~/ 12))) ~/ 4) +
        ((367 * (m - 2 - 12 * ((m - 14) ~/ 12))) ~/ 12) -
        ((3 * ((y + 4900 + ((m - 14) ~/ 12)) ~/ 100)) ~/ 4) +
        d -
        32075;
    var l = jd - 1948440 + 10632;
    final n = ((l - 1) ~/ 10631);
    l = l - 10631 * n + 354;
    final j = (((10985 - l) ~/ 5316)) * (((50 * l) ~/ 17719)) +
        ((l ~/ 5670)) * (((43 * l) ~/ 15238));
    l = l -
        (((30 - j) ~/ 15)) * (((17719 * j) ~/ 50)) -
        ((j ~/ 16)) * (((15238 * j) ~/ 43)) +
        29;
    final hm = (24 * l) ~/ 709;
    final hd = l - ((709 * hm) ~/ 24);
    final hy = 30 * n + j - 30;
    return HijriDate(hy, hm, hd);
  }
}
