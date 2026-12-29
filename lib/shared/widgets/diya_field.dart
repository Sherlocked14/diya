import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/shared/widgets/focus_ring.dart';
import 'package:diya/shared/widgets/rune_limit_formatter.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A box to write in.
class DiyaField extends StatefulWidget {
  const new({
    required this.label,
    required this.hint,
    required this.controller,
    this.maxLength,
    this.lines = 1,
    this.growsTo,
    this.isOneLine = false,
    this.isReadOnly = false,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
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

  /// The most lines the field grows to as the text gets longer, or null to keep
  /// its height.
  final int? growsTo;

  /// Whether the text itself is a single line, however many [lines] it wraps
  /// over. A line break becomes a space, and Enter ends the typing.
  final bool isOneLine;

  /// Whether the text can be read but not changed.
  final bool isReadOnly;

  /// Told each edit as the field will settle it. That is shorter than what is
  /// shown while a word being composed is over [maxLength].
  final ValueChanged<String>? onChanged;

  /// Called when Enter ends the typing. [onChanged] has told the text.
  final VoidCallback? onSubmitted;

  /// Lets the page put the cursor in the field.
  final FocusNode? focusNode;

  @override
  State<DiyaField> createState() => _DiyaFieldState();
}

class _DiyaFieldState extends State<DiyaField> {
  static const _radius = 10.0;

  static final _noBreaks = FilteringTextInputFormatter.deny(
    RegExp('\r\n|[\n\v\f\r\u0085\u2028\u2029]'),
    replacementString: ' ',
  );

  late RuneLimitFormatter? _limit;
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _setLimit();
  }

  @override
  void didUpdateWidget(DiyaField old) {
    super.didUpdateWidget(old);
    if (widget.maxLength != old.maxLength) _setLimit();
  }

  void _setLimit() {
    final max = widget.maxLength;
    _limit = max == null ? null : RuneLimitFormatter(max);
  }

  void _onFocusChange(bool isFocused) {
    setState(() => _isFocused = isFocused);
    // Leaving the field ends composing without running its formatters.
    if (_limit case final limit? when !isFocused) {
      widget.controller.value = limit.settle(widget.controller.value);
    }
  }

  void _onChanged(String _) {
    final value = widget.controller.value;
    widget.onChanged?.call((_limit?.settle(value) ?? value).text);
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
              readOnly: widget.isReadOnly,
              focusNode: widget.focusNode,
              onChanged: _onChanged,
              onSubmitted: (_) => widget.onSubmitted?.call(),
              minLines: widget.lines,
              maxLines: widget.growsTo ?? widget.lines,
              style: body.copyWith(color: colors.cream),
              decoration: InputDecoration(
                hintText: widget.hint,
                hintStyle: body.copyWith(color: colors.creamOver(0.77)),
              ),
              keyboardType: widget.isOneLine ? TextInputType.text : null,
              textInputAction: widget.isOneLine ? TextInputAction.done : null,
              inputFormatters: [if (widget.isOneLine) _noBreaks, ?_limit],
            ),
          ),
        ),
      ),
    );
  }
}
