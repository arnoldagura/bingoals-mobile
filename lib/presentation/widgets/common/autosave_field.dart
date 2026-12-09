import 'dart:async';

import 'package:flutter/material.dart';

/// A text field that saves by itself: shortly after typing stops, when it loses
/// focus and when it closes. [onSave] returns false if saving failed, in which
/// case the text stays and is sent again with the next change.
class AutosaveField extends StatefulWidget {
  final String value;
  final Future<bool> Function(String text) onSave;
  final InputDecoration decoration;
  final TextStyle? style;
  final bool required;
  final int minLines;
  final int maxLength;

  const AutosaveField({
    super.key,
    required this.value,
    required this.onSave,
    required this.decoration,
    this.style,
    this.required = false,
    this.minLines = 1,
    this.maxLength = 2000,
  });

  @override
  State<AutosaveField> createState() => _AutosaveFieldState();
}

class _AutosaveFieldState extends State<AutosaveField> {
  static const _pause = Duration(milliseconds: 800);

  late final _controller = TextEditingController(text: widget.value);
  final _focus = FocusNode();
  late String? _saved = widget.value;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(AutosaveField old) {
    super.didUpdateWidget(old);
    // Take over changes made elsewhere, but never what is being typed here.
    final untouched = _controller.text == _saved && !_focus.hasFocus;
    if (untouched && widget.value != _saved) {
      _saved = widget.value;
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _saveAfterClosing();
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_focus.hasFocus) return;
    if (widget.required && _controller.text.trim().isEmpty) {
      _controller.text = _saved ?? widget.value;
    }
    _save();
  }

  void _onChanged(String _) {
    _timer?.cancel();
    _timer = Timer(_pause, _save);
  }

  bool get _hasChanges =>
      _controller.text != _saved &&
      !(widget.required && _controller.text.trim().isEmpty);

  void _saveAfterClosing() {
    if (!_hasChanges) return;
    final text = _controller.text.trim();
    final onSave = widget.onSave;
    // Providers can't change while widgets are being removed.
    Future.microtask(() => onSave(text));
  }

  Future<void> _save() async {
    _timer?.cancel();
    if (!_hasChanges) return;
    final text = _controller.text;
    _saved = text;
    final ok = await widget.onSave(text.trim());
    if (!ok && _saved == text) _saved = null;
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    focusNode: _focus,
    onChanged: _onChanged,
    style: widget.style,
    decoration: widget.decoration.copyWith(counterText: ''),
    minLines: widget.minLines,
    maxLines: null,
    maxLength: widget.maxLength,
    textCapitalization: TextCapitalization.sentences,
  );
}
