import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_uz.dart';
import 'package:madeena_app/app/theme/app_theme.dart';
import 'package:madeena_app/core/storage/original_import.dart';
import 'package:madeena_app/features/home/home_screen.dart';
import 'package:madeena_app/features/tables/original_text.dart';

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

  group('Original tables formula & CSV', () {
    final table = {
      'id': 1,
      'n': 'Sinov',
      'cols': [
        {'id': 10, 'n': 'Nomi', 't': 'text', 'w': 1.6},
        {'id': 11, 'n': 'Miqdor', 't': 'amount', 'w': 1.2},
        {'id': 12, 'n': 'Ikki', 't': 'formula', 'w': 1.2, 'fx': '[Miqdor] * 2'},
      ],
      'rows': [
        {'id': 101, 'v': {'10': 'A', '11': 1000}},
        {'id': 102, 'v': {'10': 'B', '11': 2500}},
      ],
    };

    test('evaluates original [ColName] formula', () {
      final col = (table['cols'] as List)[2] as Map;
      final row0 = (table['rows'] as List)[0] as Map;
      final row1 = (table['rows'] as List)[1] as Map;
      expect(fxValue(table, row0, col), equals(2000));
      expect(fxValue(table, row1, col), equals(5000));
    });

    test('parses and counts original backup stats', () {
      final raw = jsonEncode({
        'app': 'sanalar-va-vazifalar',
        'v': 3,
        'u': 1,
        'data': {'tb': {'tags': [], 'tables': [table]}},
        'ls': {},
      });
      final env = parseBackup(Uint8List.fromList(utf8.encode(raw)));
      final stats = BackupStats(env);
      expect(stats.tables, equals(1));
      expect(stats.rows, equals(2));
      expect(stats.cols, equals(3));
    });
  });
}
