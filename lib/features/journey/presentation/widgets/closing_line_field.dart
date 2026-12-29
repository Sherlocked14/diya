import 'package:diya/features/journey/domain/usecases/close_day.dart';
import 'package:diya/shared/widgets/diya_field.dart';
import 'package:material_ui/material_ui.dart';

/// Where the owner writes one line about the day.
class ClosingLineField extends StatefulWidget {
  const new({
    required this.label,
    required this.initialText,
    required this.onChanged,
    super.key,
  });

  /// What a screen reader calls the field.
  final String label;

  /// Fills the field once. Later values are ignored.
  final String initialText;

  /// Told only of lines that can be saved.
  final ValueChanged<String> onChanged;

  @override
  State<ClosingLineField> createState() => _ClosingLineFieldState();
}

class _ClosingLineFieldState extends State<ClosingLineField> {
  late final _controller = TextEditingController(text: widget.initialText)
    ..addListener(_onEdit);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onEdit() {
    final text = _controller.text;
    // The field can pass its limit while the keyboard composes a word, and the
    // day may be closed at that moment.
    if (text.runes.length <= CloseDay.maxLine) widget.onChanged(text);
  }

  @override
  Widget build(BuildContext context) => DiyaField(
    label: widget.label,
    hint: 'What will you remember?',
    controller: _controller,
    maxLength: CloseDay.maxLine,
    lines: 3,
    isOneLine: true,
  );
}
