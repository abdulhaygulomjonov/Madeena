import 'package:flutter/material.dart';
import '../../app/theme/app_tokens.dart';
import '../../app/l10n/strings_ui.dart';

/// Full-text editor supporting free writing, cursor movement, select/copy/delete,
/// and `**bold**` / `_italic_` / `__underline__` markers compatible with `rtHtml` in `block-03.js`.
class RichTextMarkerEditor extends StatefulWidget {
  final String initialText;
  final bool readOnly;
  final double fontSize;
  final ValueChanged<String> onChanged;

  const RichTextMarkerEditor({
    super.key,
    required this.initialText,
    this.readOnly = false,
    this.fontSize = 15,
    required this.onChanged,
  });

  @override
  State<RichTextMarkerEditor> createState() => _RichTextMarkerEditorState();
}

class _RichTextMarkerEditorState extends State<RichTextMarkerEditor> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialText);
    _ctrl.addListener(() => widget.onChanged(_ctrl.text));
  }

  @override
  void didUpdateWidget(covariant RichTextMarkerEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialText != widget.initialText &&
        _ctrl.text != widget.initialText) {
      _ctrl.text = widget.initialText;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _wrapSelection(String left, String right) {
    final sel = _ctrl.selection;
    final text = _ctrl.text;
    if (!sel.isValid) return;
    final start = sel.start;
    final end = sel.end;
    final selected = text.substring(start, end);
    final replacement = '$left$selected$right';
    _ctrl.value = TextEditingValue(
      text: text.replaceRange(start, end, replacement),
      selection: TextSelection.collapsed(
        offset: selected.isEmpty ? start + left.length : start + replacement.length,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.readOnly)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.bd),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FmtBtn(label: 'B', bold: true, onTap: () => _wrapSelection('**', '**')),
                  _FmtBtn(label: 'I', italic: true, onTap: () => _wrapSelection('_', '_')),
                  _FmtBtn(label: 'U', underline: true, onTap: () => _wrapSelection('__', '__')),
                  _FmtBtn(
                    label: UiStr.sHammasiniTanlash,
                    onTap: () => _ctrl.selection = TextSelection(
                      baseOffset: 0,
                      extentOffset: _ctrl.text.length,
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (!widget.readOnly) const SizedBox(height: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: t.bd),
            ),
            child: TextField(
              controller: _ctrl,
              readOnly: widget.readOnly,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              style: TextStyle(
                color: t.tx,
                fontSize: widget.fontSize,
                height: 1.55,
              ),
              decoration: const InputDecoration(
                border: InputBorder.none,
                hintText: UiStr.sMatnYozing,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FmtBtn extends StatelessWidget {
  final String label;
  final bool bold;
  final bool italic;
  final bool underline;
  final VoidCallback onTap;

  const _FmtBtn({
    required this.label,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          label,
          style: TextStyle(
            color: t.ac,
            fontSize: 13,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            fontStyle: italic ? FontStyle.italic : FontStyle.normal,
            decoration: underline ? TextDecoration.underline : TextDecoration.none,
          ),
        ),
      ),
    );
  }
}
