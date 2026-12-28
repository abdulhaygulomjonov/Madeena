part of 'time_block_view.dart';

// ===========================================================================
// Umumiy yordamchilar
// ===========================================================================

Widget _label(AppTokens t, String s) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text(s, style: TextStyle(color: t.mu, fontSize: 12.5, fontWeight: FontWeight.w700)),
    );

Widget _pickBox(AppTokens t, String text, VoidCallback onTap) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: t.bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.bd),
        ),
        child: Text(text, style: TextStyle(color: t.tx, fontSize: 16)),
      ),
    );

Future<String?> _pickTime(BuildContext ctx, String cur) async {
  var h = 9, m = 0;
  try {
    h = int.parse(cur.split(':')[0]);
    m = int.parse(cur.split(':')[1]);
  } catch (err, stack) { AppLog.error(err, stack); }
  final r = await showTimePicker(
    context: ctx,
    initialTime: TimeOfDay(hour: h, minute: m),
    builder: (c, w) => MediaQuery(
      data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
      child: w!,
    ),
  );
  return r == null ? null : '${p2(r.hour)}:${p2(r.minute)}';
}

Future<String?> _pickDate(BuildContext ctx, String cur) async {
  var init = DateTime.now();
  try {
    init = pk(cur);
  } catch (err, stack) { AppLog.error(err, stack); }
  final r = await showDatePicker(
    context: ctx,
    initialDate: init,
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
  );
  return r == null ? null : keyOf(r);
}
