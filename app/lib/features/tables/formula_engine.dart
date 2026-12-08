import 'table_models.dart';

/// Formula evaluator matching `block-04.js` (`fxParse`, `fxEv`, `fxVal`):
/// Supports `=SUM(A1:A10)`, `=AVG(...)`, `=MIN(...)`, `=MAX(...)`, `=COUNT(...)`,
/// cell references (`A1`, `B2`), and arithmetic (`+`, `-`, `*`, `/`).
class FormulaEngine {
  FormulaEngine._();

  static String formatAmount(dynamic raw) {
    final numVal = toNumber(raw);
    if (numVal == null) return raw?.toString() ?? '';
    final isInt = numVal == numVal.roundToDouble();
    final s = isInt ? numVal.toInt().toString() : numVal.toStringAsFixed(2);
    return s.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]} ',
    );
  }

  static double? toNumber(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toDouble();
    final s = raw.toString().replaceAll(RegExp(r'\s+'), '').replaceAll(',', '.');
    return double.tryParse(s);
  }

  static int colLetterToIndex(String letters) {
    var res = 0;
    for (final code in letters.toUpperCase().codeUnits) {
      res = res * 26 + (code - 64);
    }
    return res - 1;
  }

  static String indexToColLetter(int idx) {
    var n = idx + 1;
    final sb = StringBuffer();
    while (n > 0) {
      final rem = (n - 1) % 26;
      sb.writeCharCode(65 + rem);
      n = (n - 1) ~/ 26;
    }
    return sb.toString().split('').reversed.join();
  }

  static String evaluate(
    String expr,
    List<TableRowModel> rows,
    List<TableCol> cols,
    int currentRow,
  ) {
    final trimmed = expr.trim();
    if (!trimmed.startsWith('=')) return trimmed;
    var body = trimmed.substring(1).trim();

    try {
      // Expand aggregate functions: SUM(A1:A10), AVG(...), MIN(...), MAX(...), COUNT(...)
      body = body.replaceAllMapped(
        RegExp(r'\b(SUM|AVG|MIN|MAX|COUNT)\(([A-Z]+\d+):([A-Z]+\d+)\)', caseSensitive: false),
        (m) {
          final fn = m.group(1)!.toUpperCase();
          final vals = _rangeValues(m.group(2)!, m.group(3)!, rows, cols);
          if (vals.isEmpty) return '0';
          switch (fn) {
            case 'SUM':
              return vals.reduce((a, b) => a + b).toString();
            case 'AVG':
              return (vals.reduce((a, b) => a + b) / vals.length).toString();
            case 'MIN':
              return vals.reduce((a, b) => a < b ? a : b).toString();
            case 'MAX':
              return vals.reduce((a, b) => a > b ? a : b).toString();
            case 'COUNT':
              return vals.length.toString();
            default:
              return '0';
          }
        },
      );

      // Replace single cell refs like A1, B2
      body = body.replaceAllMapped(RegExp(r'\b([A-Z]+)(\d+)\b', caseSensitive: false), (m) {
        final cIdx = colLetterToIndex(m.group(1)!);
        final rIdx = int.parse(m.group(2)!) - 1;
        if (rIdx < 0 || rIdx >= rows.length || cIdx < 0 || cIdx >= cols.length) return '0';
        final val = toNumber(rows[rIdx].v[cols[cIdx].id]);
        return (val ?? 0).toString();
      });

      final val = _evalArithmetic(body);
      if (val == null) return '#ERR';
      return val == val.roundToDouble()
          ? val.toInt().toString()
          : val.toStringAsFixed(2);
    } catch (_) {
      return '#ERR';
    }
  }

  static List<double> _rangeValues(
    String startRef,
    String endRef,
    List<TableRowModel> rows,
    List<TableCol> cols,
  ) {
    final m1 = RegExp(r'^([A-Z]+)(\d+)$', caseSensitive: false).firstMatch(startRef);
    final m2 = RegExp(r'^([A-Z]+)(\d+)$', caseSensitive: false).firstMatch(endRef);
    if (m1 == null || m2 == null) return [];
    final c1 = colLetterToIndex(m1.group(1)!);
    final r1 = int.parse(m1.group(2)!) - 1;
    final c2 = colLetterToIndex(m2.group(1)!);
    final r2 = int.parse(m2.group(2)!) - 1;
    final out = <double>[];
    for (var r = r1.clamp(0, rows.length - 1); r <= r2.clamp(0, rows.length - 1); r++) {
      for (var c = c1.clamp(0, cols.length - 1); c <= c2.clamp(0, cols.length - 1); c++) {
        final n = toNumber(rows[r].v[cols[c].id]);
        if (n != null) out.add(n);
      }
    }
    return out;
  }

  static double? _evalArithmetic(String expr) {
    final tokens = RegExp(r'(\d+\.?\d*|[+\-*/])')
        .allMatches(expr.replaceAll(' ', ''))
        .map((m) => m.group(0)!)
        .toList();
    if (tokens.isEmpty) return null;
    final nums = <double>[];
    final ops = <String>[];
    for (final tok in tokens) {
      if ('+-*/'.contains(tok)) {
        ops.add(tok);
      } else {
        nums.add(double.tryParse(tok) ?? 0);
      }
    }
    if (nums.isEmpty) return null;
    var i = 0;
    while (i < ops.length && i + 1 < nums.length) {
      if (ops[i] == '*' || ops[i] == '/') {
        final res = ops[i] == '*'
            ? nums[i] * nums[i + 1]
            : (nums[i + 1] == 0 ? 0.0 : nums[i] / nums[i + 1]);
        nums[i] = res;
        nums.removeAt(i + 1);
        ops.removeAt(i);
      } else {
        i++;
      }
    }
    var total = nums[0];
    for (var j = 0; j < ops.length && j + 1 < nums.length; j++) {
      if (ops[j] == '+') total += nums[j + 1];
      if (ops[j] == '-') total -= nums[j + 1];
    }
    return total;
  }

  static double sumColumn(List<TableRowModel> rows, TableCol col) {
    var total = 0.0;
    for (final r in rows) {
      final n = toNumber(r.v[col.id]);
      if (n != null) total += n;
    }
    return total;
  }
}
