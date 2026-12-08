import 'dart:convert';

enum ColType { text, amt, date, chk, img, fx, opt }

ColType colTypeFromStr(String? s) => switch (s) {
      'amt' => ColType.amt,
      'date' => ColType.date,
      'chk' => ColType.chk,
      'img' => ColType.img,
      'fx' => ColType.fx,
      'opt' => ColType.opt,
      _ => ColType.text,
    };

String colTypeToStr(ColType t) => t.name;

class TableCol {
  final String id;
  final String name;
  final ColType type;
  final double width;
  final bool visible;
  final bool bold;
  final bool italic;
  final String align; // 'left' | 'center' | 'right'
  final String? formula;
  final List<String> options;

  const TableCol({
    required this.id,
    required this.name,
    this.type = ColType.text,
    this.width = 110,
    this.visible = true,
    this.bold = false,
    this.italic = false,
    this.align = 'left',
    this.formula,
    this.options = const [],
  });

  TableCol copyWith({
    String? name,
    ColType? type,
    double? width,
    bool? visible,
    bool? bold,
    bool? italic,
    String? align,
    String? formula,
    List<String>? options,
  }) {
    return TableCol(
      id: id,
      name: name ?? this.name,
      type: type ?? this.type,
      width: width ?? this.width,
      visible: visible ?? this.visible,
      bold: bold ?? this.bold,
      italic: italic ?? this.italic,
      align: align ?? this.align,
      formula: formula ?? this.formula,
      options: options ?? this.options,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'n': name,
        't': colTypeToStr(type),
        'w': width,
        'v': visible ? 1 : 0,
        'b': bold ? 1 : 0,
        'i': italic ? 1 : 0,
        'a': align,
        if (formula != null) 'fx': formula,
        if (options.isNotEmpty) 'o': options,
      };

  factory TableCol.fromJson(Map<String, dynamic> j) => TableCol(
        id: j['id']?.toString() ?? 'c1',
        name: j['n']?.toString() ?? 'Ustun',
        type: colTypeFromStr(j['t']?.toString()),
        width: (j['w'] as num?)?.toDouble() ?? 110,
        visible: j['v'] != 0,
        bold: j['b'] == 1,
        italic: j['i'] == 1,
        align: j['a']?.toString() ?? 'left',
        formula: j['fx']?.toString(),
        options: ((j['o'] as List?) ?? []).map((e) => e.toString()).toList(),
      );
}

class TableRowModel {
  final int id;
  final Map<String, dynamic> v; // r.v[colId]
  final Map<String, String> bg; // cell fill color hex

  const TableRowModel({
    required this.id,
    required this.v,
    this.bg = const {},
  });

  TableRowModel copyWith({Map<String, dynamic>? v, Map<String, String>? bg}) =>
      TableRowModel(id: id, v: v ?? this.v, bg: bg ?? this.bg);
}

class TableModel {
  final int id;
  final String name;
  final List<TableCol> cols;
  final List<TableRowModel> rows;
  final bool compact;
  final bool infinite;

  const TableModel({
    required this.id,
    required this.name,
    required this.cols,
    required this.rows,
    this.compact = false,
    this.infinite = false,
  });

  TableModel copyWith({
    String? name,
    List<TableCol>? cols,
    List<TableRowModel>? rows,
    bool? compact,
    bool? infinite,
  }) {
    return TableModel(
      id: id,
      name: name ?? this.name,
      cols: cols ?? this.cols,
      rows: rows ?? this.rows,
      compact: compact ?? this.compact,
      infinite: infinite ?? this.infinite,
    );
  }

  String toCsv() {
    final visCols = cols.where((c) => c.visible).toList();
    final sb = StringBuffer();
    sb.writeln(visCols.map((c) => '"${c.name.replaceAll('"', '""')}"').join(','));
    for (final r in rows) {
      sb.writeln(visCols.map((c) {
        final val = (r.v[c.id] ?? '').toString().replaceAll('"', '""');
        return '"$val"';
      }).join(','));
    }
    return sb.toString();
  }

  String colsToJson() => jsonEncode(cols.map((c) => c.toJson()).toList());
}

class CellCoord {
  final int row;
  final int col;
  const CellCoord(this.row, this.col);

  @override
  bool operator ==(Object other) =>
      other is CellCoord && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);
}
