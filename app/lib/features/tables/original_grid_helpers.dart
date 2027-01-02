part of 'original_grid_screen.dart';

/// Rasm: asl ilovadagidek 240 px, JPEG 72, data URL.
Future<String?> _pickImage() async {
  final file = await openFile(acceptedTypeGroups: const [XTypeGroup(label: UiStr.sRasm, mimeTypes: ['image/*'])]);
  if (file == null) return null;
  // Katta rasmni ochish og'ir: ekran qotmasligi uchun alohida oqimda.
  return compute(_shrinkImage, await file.readAsBytes());
}

String? _shrinkImage(Uint8List bytes) {
  var im = img.decodeImage(bytes);
  if (im == null) return null;
  im = img.bakeOrientation(im);
  final s = math.min(1.0, 240 / math.max(im.width, im.height));
  final small = img.copyResize(im,
      width: math.max(1, (im.width * s).round()), height: math.max(1, (im.height * s).round()));
  return 'data:image/jpeg;base64,${base64Encode(img.encodeJpg(small, quality: 72))}';
}

final _images = <String, Uint8List?>{};
Uint8List? _imageBytes(String url) => _images.putIfAbsent(url, () {
      try {
        return base64Decode(url.substring(url.indexOf(',') + 1));
      } on FormatException {
        return null;
      }
    });

Widget _image(String url) {
  final bytes = _imageBytes(url);
  return bytes == null ? const Icon(Icons.broken_image_outlined) : Image.memory(bytes, gaplessPlayback: true);
}

class _ViewRow {
  final Map r;
  final int index;
  _ViewRow(this.r, this.index);
}

class _Snap {
  final Map row;
  final String col;
  final bool hadValue, hadBg;
  final Object? value, bg;
  _Snap(this.row, this.col)
      : hadValue = (row[K.v] as Map).containsKey(col),
        value = row[K.v][col],
        hadBg = (row[K.bg] as Map?)?.containsKey(col) ?? false,
        bg = (row[K.bg] as Map?)?[col];
}

class _Clip {
  final String tsv;
  /// Har katak: [qiymat, ustun turi, rang]
  final List<List<List<Object?>>> cells;
  _Clip(this.tsv, this.cells);
}

_Clip? _clip;

void _setBg(Map row, String col, Object? hex) {
  var bg = row[K.bg] as Map?;
  if (hex == null || hex == '') {
    bg?.remove(col);
    if (bg != null && bg.isEmpty) row.remove('bg');
  } else {
    if (bg == null) row[K.bg] = bg = <String, Object?>{};
    bg[col] = hex;
  }
}

void _setValue(Map row, String col, Object? v) {
  final values = row[K.v] as Map;
  if (v == null || v == '') {
    values.remove(col);
  } else {
    values[col] = v;
  }
}
