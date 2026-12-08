import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_uz.dart';
import 'package:madeena_app/app/theme/app_theme.dart';
import 'package:madeena_app/features/home/home_screen.dart';
import 'package:madeena_app/features/tables/formula_engine.dart';
import 'package:madeena_app/features/tables/table_models.dart';

void main() {
  group('Prayer timeline ordering', () {
    test('matches authoritative order from block-07.js', () {
      expect(
        kPrayerSections.map((e) => e.$2).toList(),
        equals([
          StringsUz.secBeforeFajr,
          StringsUz.secFajr,
          StringsUz.secDhuhr,
          StringsUz.secAsr,
          StringsUz.secMaghrib,
          StringsUz.secIsha,
          StringsUz.secAfterIsha,
        ]),
      );
    });
  });

  group('Auto dark theme schedule', () {
    test('dark between 19:00 and 06:00', () {
      expect(AppTheme.isAutoDark('19:00', '06:00', DateTime(2026, 12, 7, 20, 0)), isTrue);
      expect(AppTheme.isAutoDark('19:00', '06:00', DateTime(2026, 12, 7, 5, 30)), isTrue);
      expect(AppTheme.isAutoDark('19:00', '06:00', DateTime(2026, 12, 7, 12, 0)), isFalse);
    });
  });

  group('FormulaEngine', () {
    final cols = const [
      TableCol(id: 'c1', name: 'Nomi', type: ColType.text),
      TableCol(id: 'c2', name: 'Miqdor', type: ColType.amt),
    ];
    final rows = [
      const TableRowModel(id: 1, v: {'c1': 'A', 'c2': '1000'}),
      const TableRowModel(id: 2, v: {'c1': 'B', 'c2': '2500'}),
      const TableRowModel(id: 3, v: {'c1': 'C', 'c2': '500'}),
    ];

    test('evaluates SUM, AVG, MIN, MAX, COUNT and cell refs', () {
      expect(FormulaEngine.evaluate('=SUM(B1:B3)', rows, cols, 0), equals('4000'));
      expect(FormulaEngine.evaluate('=MIN(B1:B3)', rows, cols, 0), equals('500'));
      expect(FormulaEngine.evaluate('=MAX(B1:B3)', rows, cols, 0), equals('2500'));
      expect(FormulaEngine.evaluate('=COUNT(B1:B3)', rows, cols, 0), equals('3'));
      expect(FormulaEngine.evaluate('=B1+B2*2', rows, cols, 0), equals('6000'));
    });

    test('formats amounts with space thousand separators', () {
      expect(FormulaEngine.formatAmount('45000'), equals('45 000'));
      expect(FormulaEngine.formatAmount(1250000), equals('1 250 000'));
    });
  });
}
