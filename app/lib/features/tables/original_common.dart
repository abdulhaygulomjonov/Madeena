import '../../core/app_log.dart';
import '../../core/user_error.dart';
import 'package:flutter/material.dart';
import '../../core/storage/original_import.dart';
import '../../app/l10n/strings_ui.dart';

/// Asl ilova (block-01/04.js) bilan bir xil yordamchilar.
const palette = [
  '#ffd6d6', '#ffe0b8', '#fff3a8', '#d6f5c9', '#c4f0ea', '#cfe3ff', '#e3d6ff', '#ffd3ec', '#ef5350',
  '#ffa726', '#ffee58', '#C8804E', '#26c6da', '#42a5f5', '#ab47bc', '#ec407a', '#cfd8dc', '#455a64',
];
const tagColors = [
  '#ee5f93', '#d32f2f', '#ee8a2b', '#f2b544', '#9fb21c', '#C8804E',
  '#1e88e5', '#2a3492', '#9b5de5', '#8d6e63', '#607d8b',
];
const colTypes = {
  'formula': 'Formula',
  'amount': 'Summa',
  'select': 'Tanlanadigan',
  'check': 'Belgi',
  'text': 'Matn',
  'date': 'Sana',
  'image': 'Rasm',
};
const colWidths = {'formula': 1.2, 'amount': 1.2, 'select': 1.6, 'check': 1.0, 'text': 1.6, 'date': 1.7, 'image': 1.2};

int _lastId = 0;
int newId() {
  final now = DateTime.now().millisecondsSinceEpoch;
  return _lastId = now > _lastId ? now : _lastId + 1;
}

Color? hexColor(dynamic v) {
  if (v is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(v)) return null;
  return Color(0xFF000000 | int.parse(v.substring(1), radix: 16));
}

String toHex(Color c) {
  final r = ((c.r * 255).round() & 0xff).toRadixString(16).padLeft(2, '0');
  final g = ((c.g * 255).round() & 0xff).toRadixString(16).padLeft(2, '0');
  final b = ((c.b * 255).round() & 0xff).toRadixString(16).padLeft(2, '0');
  return '#$r$g$b';
}

Color textOn(Color c) {
  final luma = ((c.value >> 16 & 255) * 299 + (c.value >> 8 & 255) * 587 + (c.value & 255) * 114) / 1000;
  return luma > 150 ? const Color(0xFF111111) : const Color(0xFFFFF9F0);
}

String isoDate(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

/// fmtD: 2026-12-06 -> 12/6/26
String shortDate(String s) {
  final p = s.split('-');
  if (p.length < 3) return s;
  final m = int.tryParse(p[1]), d = int.tryParse(p[2]);
  if (m == null || d == null || p[0].length < 4) return s;
  return '$m/$d/${p[0].substring(2)}';
}

/// fmtN
String fmtNum(dynamic v) {
  final n = v is num ? v : num.tryParse('${v ?? ''}');
  if (n == null || !n.isFinite) return '';
  final r = (n * 1000).round() / 1000;
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : '$r';
}

/// Asl `tbGroupKey(n)`: nom boshidagi raqam bo'yicha guruhlash.
String tbGroupKey(String n) {
  final m = RegExp(r'^\s*(\d+)').firstMatch(n);
  return m != null ? m.group(1)! : '';
}

/// Yangi bo'sh qator: hech bir katak (sana, belgi va h.k.) o'zidan to'ldirilmaydi.
Map<String, dynamic> blankRow(Map table) => {'id': newId(), 'v': <String, dynamic>{}};

/// Saqlash; xato bo'lsa ekranda aytiladi.
Future<void> persist(BuildContext context, Map<String, dynamic> env) async {
  final messenger = ScaffoldMessenger.of(context);
  final now = DateTime.now().millisecondsSinceEpoch;
  env['u'] = now;
  if (env['data'] is Map) {
    (env['data'] as Map)['u'] = now;
  }
  Future<void> save() async {
    try {
      await saveWork(env);
    } catch (e, st) {
      AppLog.error(e, st, 'tables_save');
      messenger.showSnackBar(SnackBar(
        content: Text('${UiStr.errSave}. ${userError(e)}'),
        action: SnackBarAction(label: UiStr.qaytaUrinish, onPressed: save),
      ));
    }
  }

  await save();
}

/// null = bekor qilindi.
Future<String?> askText(BuildContext context, String title, String initial, {TextInputType? keyboard}) {
  var value = initial;
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextFormField(
        initialValue: initial,
        autofocus: true,
        keyboardType: keyboard,
        maxLines: keyboard == null ? null : 1,
        onChanged: (v) => value = v,
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text(UiStr.sBekor)),
        TextButton(onPressed: () => Navigator.pop(ctx, ''), child: const Text(UiStr.sTozalash)),
        FilledButton(onPressed: () => Navigator.pop(ctx, value), child: const Text(UiStr.sSaqlash)),
      ],
    ),
  );
}

Future<T?> pickMenu<T>(BuildContext context, String title, Map<T, String> items) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
          for (final e in items.entries)
            ListTile(title: Text(e.value), onTap: () => Navigator.pop(ctx, e.key)),
        ]),
      ),
    );

/// '' = rangsiz, null = bekor, '#RRGGBB' = rang (palitra + ixtiyoriy rang tanlash).
Future<String?> pickColor(BuildContext context, [List<String> colors = palette]) async {
  final res = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final c in colors)
                InkWell(
                  onTap: () => Navigator.pop(ctx, c),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: hexColor(c),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.black12),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: () => Navigator.pop(ctx, '__custom__'),
                  icon: const Icon(Icons.colorize_rounded),
                  label: const Text(UiStr.sIxtiyoriyRang),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, ''),
                  child: const Text(UiStr.sRangsiz),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  if (res != '__custom__' || !context.mounted) return res;
  return _pickCustomHexColor(context);
}

Future<String?> _pickCustomHexColor(BuildContext context) {
  double r = 200, g = 128, b = 78;
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSt) {
        final col = Color.fromARGB(255, r.round(), g.round(), b.round());
        final hex = toHex(col);
        return AlertDialog(
          title: const Text(UiStr.sIxtiyoriyRang2),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 48,
                width: double.infinity,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: col,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.black12),
                ),
                child: Text(hex.toUpperCase(), style: TextStyle(color: textOn(col), fontWeight: FontWeight.w700)),
              ),
              Slider(
                value: r,
                min: 0,
                max: 255,
                activeColor: Colors.red,
                onChanged: (v) => setSt(() => r = v),
              ),
              Slider(
                value: g,
                min: 0,
                max: 255,
                activeColor: Colors.green,
                onChanged: (v) => setSt(() => g = v),
              ),
              Slider(
                value: b,
                min: 0,
                max: 255,
                activeColor: Colors.blue,
                onChanged: (v) => setSt(() => b = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text(UiStr.sBekor)),
            FilledButton(onPressed: () => Navigator.pop(ctx, hex), child: const Text(UiStr.sTanlash)),
          ],
        );
      },
    ),
  );
}

Future<bool> confirmDelete(BuildContext context, String text) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(content: Text(text), actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text(UiStr.sBekor)),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text(UiStr.sOchirish2)),
      ]),
    ) ??
    false;
