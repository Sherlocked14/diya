import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/shared/widgets/focus_ring.dart';
import 'package:diya/shared/widgets/rune_limit_formatter.dart';
import 'package:material_ui/material_ui.dart';

/// A box to write in.
class DiyaField extends StatefulWidget {
  const new({
    required this.label,
    required this.hint,
    required this.controller,
    this.maxLength,
    this.lines = 1,
    super.key,
  });

  /// What a screen reader calls the field. It is not shown.
  final String label;

  final String hint;
  final TextEditingController controller;

  /// The most code points the field holds, or null for no limit. Text can pass
  /// it for a moment while the keyboard is still composing a word.
  final int? maxLength;

  final int lines;

  @override
  State<DiyaField> createState() => _DiyaFieldState();
}

class _DiyaFieldState extends State<DiyaField> {
  static const _radius = 10.0;

  bool _isFocused = false;

  void _onFocusChange(bool isFocused) {
    setState(() => _isFocused = isFocused);
    // Leaving the field ends composing without running its formatters.
    if (widget.maxLength case final max? when !isFocused) {
      final value = widget.controller.value;
      widget.controller.value = RuneLimitFormatter(max)
          .formatEditUpdate(value, value.copyWith(composing: TextRange.empty));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final body = context.text.body;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: _onFocusChange,
      child: FocusRing(
        isVisible: _isFocused,
        radius: _radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.field,
            border: Border.all(color: colors.creamOver(0.4)),
            borderRadius: BorderRadius.circular(_radius),
          ),
          child: Semantics(
            label: widget.label,
            child: TextField(
              controller: widget.controller,
              minLines: widget.lines,
              maxLines: widget.lines,
              style: body.copyWith(color: colors.cream),
              decoration: InputDecoration(
                hintText: widget.hint,
                hintStyle: body.copyWith(color: colors.creamOver(0.68)),
              ),
              inputFormatters: [
                if (widget.maxLength case final max?) RuneLimitFormatter(max),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
