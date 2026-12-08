import 'package:flutter/material.dart';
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
      } else if (key == '=') {
        _result = _eval(_expr);
      } else {
        _expr += key;
        _result = _eval(_expr);
      }
    });
  }

  String _eval(String raw) {
    if (raw.isEmpty) return '0';
    try {
      final clean = raw.replaceAll('×', '*').replaceAll('÷', '/');
      final tokens = RegExp(r'(\d+\.?\d*|[+\-*/])').allMatches(clean).map((m) => m.group(0)!).toList();
      if (tokens.isEmpty) return '0';
      final nums = <double>[];
      final ops = <String>[];
      for (final tok in tokens) {
        if ('+-*/'.contains(tok)) {
          ops.add(tok);
        } else {
          nums.add(double.tryParse(tok) ?? 0);
        }
      }
      if (nums.isEmpty) return '0';
      // Handle * and / first
      var i = 0;
      while (i < ops.length && i + 1 < nums.length) {
        if (ops[i] == '*' || ops[i] == '/') {
          final a = nums[i];
          final b = nums[i + 1];
          final res = ops[i] == '*' ? a * b : (b == 0 ? 0.0 : a / b);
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
      if (total == total.roundToDouble()) return total.toInt().toString();
      return total.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
    } catch (_) {
      return _result;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const keys = [
      ['C', '⌫', '÷', '×'],
      ['7', '8', '9', '-'],
      ['4', '5', '6', '+'],
      ['1', '2', '3', '='],
      ['0', '.', '00', '='],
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
              children: keys.map((row) {
                return Expanded(
                  child: Row(
                    children: row.map((k) {
                      final isOp = 'C⌫÷×-+='.contains(k);
                      final isEq = k == '=';
                      return Expanded(
                        child: Padding(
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
                                  style: TextStyle(
                                    color: isEq ? t.onAc : (isOp ? t.ac : t.tx),
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
