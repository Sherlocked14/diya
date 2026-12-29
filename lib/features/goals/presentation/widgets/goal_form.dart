import 'dart:async';

import 'package:diya/core/theme/space.dart';
import 'package:diya/features/goals/domain/entities/goal.dart';
import 'package:diya/features/goals/domain/entities/goal_repeat.dart';
import 'package:diya/shared/haptics.dart';
import 'package:diya/shared/widgets/above_keyboard.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:diya/shared/widgets/diya_field.dart';
import 'package:diya/shared/widgets/diya_option.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Where a new goal is written.
class GoalForm extends StatefulWidget {
  const new({required this.around, required this.onAdd, super.key});

  /// What else on the page takes room from the form or pushes it down.
  final Object? around;

  /// Saves a goal, and tells whether that worked.
  final Future<bool> Function(String text, GoalRepeat repeat) onAdd;

  @override
  State<GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends State<GoalForm> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  /// The goal as the field settles it. While a word is being composed, the
  /// field itself may show more than fits.
  String _text = '';
  GoalRepeat _repeat = GoalRepeat.daily;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onPressed() {
    if (_text.trim().isNotEmpty) return unawaited(_add());
    if (!_focus.hasFocus) return _focus.requestFocus();
    // Putting the keyboard away leaves the focus, and asking for the focus
    // again would not bring it back.
    unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.show'));
  }

  void _choose(GoalRepeat repeat) {
    if (repeat == _repeat) return;
    Haptics.tick();
    setState(() => _repeat = repeat);
  }

  Future<void> _add() async {
    final text = _text;
    final isSaved = await widget.onAdd(text, _repeat);
    // Anything typed in the meantime is not saved yet, so it stays.
    if (!isSaved || !mounted || _text != text) return;
    _controller.clear();
    _text = '';
  }

  @override
  Widget build(BuildContext context) => AboveKeyboard(
    around: widget.around,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The field at least, where the whole form does not fit.
        AboveKeyboard(
          around: widget.around,
          child: DiyaField(
            label: 'New goal',
            hint: 'A new goal',
            controller: _controller,
            focusNode: _focus,
            maxLength: Goal.maxText,
            // With a single line, Flutter drops a pasted line break and joins
            // the words around it.
            growsTo: 3,
            isOneLine: true,
            onChanged: (text) => _text = text,
            onSubmitted: () => unawaited(_add()),
          ),
        ),
        const SizedBox(height: Space.s),
        Wrap(
          spacing: Space.m,
          children: [
            for (final (repeat, label) in [
              (GoalRepeat.daily, 'Every day'),
              (GoalRepeat.once, 'Just once'),
            ])
              DiyaOption(
                label: label,
                isSelected: repeat == _repeat,
                onPressed: () => _choose(repeat),
              ),
          ],
        ),
        const SizedBox(height: Space.m),
        DiyaButton(label: 'Add goal', onPressed: _onPressed),
      ],
    ),
  );
}
