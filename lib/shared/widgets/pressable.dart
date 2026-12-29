import 'package:diya/shared/widgets/focus_ring.dart';
import 'package:material_ui/material_ui.dart';

/// The behaviour every button shares: taps, the keyboard, screen readers and
/// being disabled. Material's buttons are not used because their highlights
/// animate even when motion is reduced.
class Pressable extends StatefulWidget {
  const new({
    required this.onPressed,
    required this.child,
    this.onLongPress,
    this.radius = 4,
    super.key,
  });

  static const minSize = 48.0;

  /// Null when the button is disabled.
  final VoidCallback? onPressed;

  /// Called instead of [onPressed] when the button is held. Hard to find, so
  /// offer the same in another way too.
  final VoidCallback? onLongPress;

  /// The corners of [child], for the focus ring.
  final double radius;

  final Widget child;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _isFocused = false;

  void _press() {
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.onPressed != null;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: isEnabled,
        child: FocusableActionDetector(
          enabled: isEnabled,
          mouseCursor: isEnabled
              ? SystemMouseCursors.click
              : SystemMouseCursors.basic,
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) => _press(),
            ),
          },
          onShowFocusHighlight: (isFocused) =>
              setState(() => _isFocused = isFocused),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: isEnabled ? Feedback.wrapForTap(_press, context) : null,
            onLongPress: isEnabled ? widget.onLongPress : null,
            child: Opacity(
              opacity: isEnabled ? 1 : 0.35,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: Pressable.minSize,
                  minHeight: Pressable.minSize,
                ),
                child: FocusRing(
                  isVisible: _isFocused,
                  radius: widget.radius,
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
