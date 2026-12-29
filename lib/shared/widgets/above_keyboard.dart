import 'dart:math';

import 'package:diya/core/theme/space.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Scrolls the page until all of [child] is above the keyboard, while something
/// in it has the focus, and again when it grows. A text field itself only looks
/// after the line with the cursor.
class AboveKeyboard extends StatefulWidget {
  const new({required this.around, required this.child, super.key});

  /// What else on the page takes room from [child] or pushes it down. When this
  /// changes, a child that is partly covered is brought back into sight.
  final Object? around;

  final Widget child;

  @override
  State<AboveKeyboard> createState() => _AboveKeyboardState();
}

class _AboveKeyboardState extends State<AboveKeyboard>
    with WidgetsBindingObserver {
  double _keyboard = 0;
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didUpdateWidget(AboveKeyboard old) {
    super.didUpdateWidget(old);
    if (widget.around != old.around) _keepInSight(onlyIfPartly: true);
  }

  @override
  void didChangeMetrics() {
    final keyboard = View.of(context).viewInsets.bottom;
    // Only as it rises, or closing it would pull the page back to the child.
    if (keyboard > _keyboard) _keepInSight();
    _keyboard = keyboard;
  }

  void _onFocusChange(bool isFocused) {
    _isFocused = isFocused;
    // The keyboard may already be up.
    if (isFocused) _keepInSight();
  }

  /// With [onlyIfPartly], a child that is out of sight is left there.
  void _keepInSight({bool onlyIfPartly = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_isFocused) return;
      final position = Scrollable.of(context).position;
      final child = context.findRenderObject()! as RenderBox;
      final height = child.size.height;
      final edge = RenderAbstractViewport.of(child).getOffsetToReveal(child, 1);
      // The ring around a field needs room as well.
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
    child: NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        _keepInSight(onlyIfPartly: true);
        // Another of these may stand around this one.
        return false;
      },
      child: SizeChangedLayoutNotifier(child: widget.child),
    ),
  );
}
