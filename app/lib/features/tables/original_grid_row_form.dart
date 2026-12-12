part of 'original_grid_screen.dart';

/// Qator formasi. Natija JSON matn: {action: save|more|del|ins, v: {...}}.
class _RowForm extends StatefulWidget {
  final Map table, row;
  final bool isNew;
  const _RowForm(this.table, this.row, {required this.isNew});
  @override
  State<_RowForm> createState() => _RowFormState();
}

class _RowFormState extends State<_RowForm> {
  late final Map<String, dynamic> v = Map<String, dynamic>.from(widget.row['v'] as Map);

  void _done(String action) => Navigator.of(context).pop(jsonEncode({'action': action, 'v': v}));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.isNew ? 'Yangi qator' : 'Qator'), actions: [
        TextButton(onPressed: () => _done('save'), child: const Text(UiStr.sSaqlash)),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        for (final c in widget.table['cols'] as List)
          if (c['t'] != 'formula') _field(c as Map),
        if (widget.isNew)
          OutlinedButton(onPressed: () => _done('more'), child: const Text(UiStr.sSaqlashVaYanaQoshish))
        else ...[
          OutlinedButton(onPressed: () => _done('ins'), child: const Text(UiStr.sPastigaBoshQatorQoshish)),
          TextButton(
            onPressed: () async {
              if (await confirmDelete(context, 'Qator o\'chirilsinmi?') && mounted) _done('del');
            },
            child: const Text(UiStr.sQatorniOchirish),
          ),
        ],
      ]),
    );
  }

  Widget _field(Map c) {
    final id = '${c['id']}';
    void put(dynamic x) => setState(() {
          if (x == null || x == '') {
            v.remove(id);
          } else {
            v[id] = x;
          }
        });
    switch (c['t']) {
      case 'check':
        return CheckboxListTile(
          title: Text('${c['n']}'),
          value: jsTruthy(v[id]),
          onChanged: (on) => put(on == true ? 1 : null),
        );
      case 'date':
        return ListTile(
          title: Text('${c['n']}'),
          subtitle: Text(shortDate('${v[id] ?? ''}')),
          trailing: IconButton(tooltip: UiStr.sTozalash, onPressed: () => put(null), icon: const Icon(Icons.clear)),
          onTap: () async {
            final d = await showDatePicker(
              context: context,
              initialDate: DateTime.tryParse('${v[id]}') ?? DateTime.now(),
              firstDate: DateTime(1900),
              lastDate: DateTime(2200),
            );
            if (d != null && mounted) put(isoDate(d));
          },
        );
      case 'image':
        return ListTile(
          title: Text('${c['n']}'),
          leading: v[id] is String ? SizedBox(width: 56, child: _image(v[id] as String)) : null,
          trailing: IconButton(tooltip: UiStr.sTozalash, onPressed: () => put(null), icon: const Icon(Icons.clear)),
          onTap: () async {
            final url = await _pickImage();
            if (url != null && mounted) put(url);
          },
        );
      default:
        final amount = c['t'] == 'amount';
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextFormField(
            initialValue: '${v[id] ?? ''}',
            decoration: InputDecoration(labelText: '${c['n']}'),
            keyboardType: amount ? const TextInputType.numberWithOptions(decimal: true, signed: true) : null,
            onChanged: (s) {
              final x = amount ? num.tryParse(s.replaceAll(',', '.')) : s;
              if (x == null || x == '') {
                v.remove(id);
              } else {
                v[id] = x;
              }
            },
          ),
        );
    }
  }
}
