import 'dart:math';

import 'package:diya/core/theme/space.dart';
import 'package:diya/shared/widgets/diya_field.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Where the owner writes about the day.
class NotesField extends StatefulWidget {
  const new({
    required this.initialText,
    required this.hasFailed,
    required this.onChanged,
    required this.onHide,
    super.key,
  });

  /// Fills the field once. Later values are ignored, so that news never
  /// disturbs what is being typed.
  final String initialText;

  /// Whether the page shows that a save failed, which takes room from it.
  final bool hasFailed;

  final ValueChanged<String> onChanged;

  /// Called when the app leaves the screen, and may never come back.
  final VoidCallback onHide;

  @override
  State<NotesField> createState() => _NotesFieldState();
}

class _NotesFieldState extends State<NotesField> with WidgetsBindingObserver {
  late final TextEditingController _controller;
  late String _text;
  double _keyboard = 0;
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _text = widget.initialText;
    _controller = TextEditingController(text: _text)..addListener(_onEdit);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(NotesField old) {
    super.didUpdateWidget(old);
    if (widget.hasFailed && !old.hasFailed) _keepInSight(onlyIfPartly: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden ||
          AppLifecycleState.paused ||
          AppLifecycleState.detached:
        widget.onHide();
      case AppLifecycleState.resumed || AppLifecycleState.inactive:
        break;
    }
  }

  @override
  void didChangeMetrics() {
    final keyboard = View.of(context).viewInsets.bottom;
    // Only as it rises, or closing it would pull the page back to the notes.
    if (keyboard > _keyboard) _keepInSight();
    _keyboard = keyboard;
  }

  void _onEdit() {
    // Moving the cursor comes here too.
    if (_controller.text == _text) return;
    _text = _controller.text;
    widget.onChanged(_text);
  }

  void _onFocusChange(bool isFocused) {
    _isFocused = isFocused;
    // The keyboard may already be up.
    if (isFocused) _keepInSight();
  }

  /// Scrolls until the whole field is above the keyboard. The text field itself
  /// only looks after the line with the cursor.
  ///
  /// With [onlyIfPartly], a field that is out of sight is left there.
  void _keepInSight({bool onlyIfPartly = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_isFocused) return;
      final position = Scrollable.of(context).position;
      final field = context.findRenderObject()! as RenderBox;
      final height = field.size.height;
      final edge = RenderAbstractViewport.of(field).getOffsetToReveal(field, 1);
      // The ring around the field needs room as well.
      final end = min(edge.offset + Space.s, position.maxScrollExtent);
      final covered = end - position.pixels;
      if (covered <= 0 || height > position.viewportDimension) return;
      if (onlyIfPartly && covered >= height) return;
      position.jumpTo(end);
    });
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: _onFocusChange,
    child: DiyaField(
      label: 'Notes',
      hint: 'Anything worth keeping',
      controller: _controller,
      lines: 3,
    ),
  );
}
