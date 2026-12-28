import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/features/tables/fast_grid.dart';

void main() {
  testWidgets('5000x100: faqat ko‘ringan kataklar so‘raladi, surish va bosish ishlaydi', (tester) async {
    final ctrl = FastGridController();
    final asked = <(int, int)>{};
    (int, int)? tapped;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: FastGrid(
          controller: ctrl,
          rowCount: 5000,
          colWidths: List.filled(100, 90.0),
          rowHeight: 40,
          labelWidth: 44,
          fontSize: 14,
          padding: 4,
          textStyle: const TextStyle(fontSize: 14),
          headColor: Colors.white,
          lineColor: Colors.grey,
          selectColor: Colors.blue,
          cell: (r, c) {
            asked.add((r, c));
            return GridCell(text: '$r:$c');
          },
          onTap: (r, c) => tapped = (r, c),
          onLongPress: (r, c) => false,
          onSelectDrag: (r, c) {},
        ),
      ),
    ));
    expect(asked.length, lessThan(500));

    await tester.tapAt(const Offset(60, 60));
    expect(tapped, (0, 0));

    await tester.drag(find.byType(FastGrid), const Offset(-200, -300));
    await tester.pumpAndSettle();
    expect(ctrl.offset.dx, greaterThan(0));
    expect(ctrl.offset.dy, greaterThan(0));

    ctrl.jumpTo(const Offset(1e9, 1e9));
    await tester.pump();
    expect(asked, contains((4999, 99)));
  });
}
