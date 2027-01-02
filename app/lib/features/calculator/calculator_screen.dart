import '../../core/app_log.dart';
import 'package:flutter/material.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';

/// Full-screen Calculator (Hisoblagich) filling both portrait and landscape with zero white strip.
class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  String _expr = '';
  String _result = '0';

  void _press(String key) {
    setState(() {
      if (key == 'C') {
        _expr = '';
        _result = '0';
      } else if (key == '⌫') {
        if (_expr.isNotEmpty) _expr = _expr.substring(0, _expr.length - 1);
        _result = _eval(_expr);
      } else if (key == '=') {
        _result = _eval(_expr);
        // Tugallangan ifoda bo'lsa natija bilan davom etiladi.
        if (RegExp(r'[0-9)]$').hasMatch(_expr) && !_expr.contains('..') && double.tryParse(_result) != null && !_result.contains('e')) {
          _expr = _result;
        }
      } else if (key == '( )') {
        _expr += _nextParen();
        _result = _eval(_expr);
      } else {
        _expr += key;
        _result = _eval(_expr);
      }
    });
  }

  /// Bitta qavs tugmasi: kerak bo'lsa ochadi, ochiq qavs bo'lsa yopadi.
  String _nextParen() {
    final open = '('.allMatches(_expr).length;
    final close = ')'.allMatches(_expr).length;
    final last = _expr.isEmpty ? '' : _expr[_expr.length - 1];
    final afterValue = RegExp(r'[0-9.)]').hasMatch(last);
    if (open > close && afterValue) return ')';
    if (afterValue) return '×(';
    return '(';
  }

  String _eval(String raw) {
    if (raw.isEmpty) return '0';
    try {
      var clean = raw.replaceAll('×', '*').replaceAll('÷', '/');
      // Oxiridagi tugallanmagan amalni olib tashlaymiz va ochiq qavslarni yopamiz.
      clean = clean.replaceFirst(RegExp(r'[+\-*/(]+$'), '');
      if (clean.isEmpty) return '0';
      final open = '('.allMatches(clean).length;
      final close = ')'.allMatches(clean).length;
      if (close > open) return _result;
      clean += ')' * (open - close);

      final tokens = RegExp(r'(\d+\.?\d*|\.\d+|[+\-*/()])').allMatches(clean).map((m) => m.group(0)!).toList();
      var pos = 0;

      late double Function() term;
      late double Function() factor;

      double expr() {
        var v = term();
        while (pos < tokens.length && (tokens[pos] == '+' || tokens[pos] == '-')) {
          final op = tokens[pos++];
          final r = term();
          v = op == '+' ? v + r : v - r;
        }
        return v;
      }

      term = () {
        var v = factor();
        while (pos < tokens.length && (tokens[pos] == '*' || tokens[pos] == '/')) {
          final op = tokens[pos++];
          final r = factor();
          v = op == '*' ? v * r : v / r; // 0 ga bo'lish pastda ushlanadi
        }
        return v;
      };

      factor = () {
        if (pos >= tokens.length) throw const FormatException('end');
        final tok = tokens[pos++];
        if (tok == '-') return -factor();
        if (tok == '+') return factor();
        if (tok == '(') {
          final v = expr();
          if (pos >= tokens.length || tokens[pos] != ')') throw const FormatException(')');
          pos++;
          return v;
        }
        final n = double.tryParse(tok);
        if (n == null) throw FormatException(tok);
        return n;
      };

      final total = expr();
      if (pos != tokens.length) return _result;
      if (!total.isFinite) return '—';
      // double ~15 xonagacha aniq: kattarog'i int chegarasida noto'g'ri raqamga aylanardi.
      if (total.abs() >= 1e15) return total.toStringAsPrecision(10);
      if (total == total.roundToDouble()) return total.toInt().toString();
      return total.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
    } on FormatException {
      // Tugallanmagan ifoda yozilayotganda kutilgan holat: oxirgi natija qoladi.
      return _result;
    } catch (caughtError, caughtStack) {
      AppLog.error(caughtError, caughtStack, 'calculator_screen');
      return _result;
    }
  }

  Widget _key(String k, AppTokens t) {
    final isOp = const ['C', '⌫', '( )', '÷', '×', '-', '+', '='].contains(k);
    final isEq = k == '=';
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Material(
        color: isEq ? t.ac : t.card,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _press(k),
          child: Center(
            child: Text(
              k,
              semanticsLabel: k == '⌫' ? StringsUz.a11yOchirish : null,
              style: TextStyle(
                color: isEq ? t.onAc : (isOp ? t.ac : t.tx),
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const topRows = [
      ['C', '( )', '÷', '×'],
      ['7', '8', '9', '-'],
      ['4', '5', '6', '+'],
    ];
    const bottomRows = [
      ['1', '2', '3'],
      ['0', '.', '⌫'],
    ];

    return Container(
      color: t.bg,
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      child: Column(
        children: [
          Expanded(
            flex: 2,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: t.card,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: t.bd),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _expr.isEmpty ? '0' : _expr,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: t.mu, fontSize: 22),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _result,
                      style: TextStyle(
                        color: t.tx,
                        fontSize: 44,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            flex: 4,
            child: Column(
              children: [
                for (final row in topRows)
                  Expanded(
                    child: Row(
                      children: [for (final k in row) Expanded(child: _key(k, t))],
                    ),
                  ),
                Expanded(
                  flex: 2,
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Column(
                          children: [
                            for (final row in bottomRows)
                              Expanded(
                                child: Row(
                                  children: [for (final k in row) Expanded(child: _key(k, t))],
                                ),
                              ),
                          ],
                        ),
                      ),
                      Expanded(child: _key('=', t)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
