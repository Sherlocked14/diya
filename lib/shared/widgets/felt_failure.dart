import 'package:diya/shared/haptics.dart';
import 'package:flutter/widgets.dart';

/// Lets each failure be felt while [child] tells of it. The next failure can
/// come while the message still stands there.
class FeltFailure extends StatefulWidget {
  const new({required this.failures, required this.child, super.key});

  /// How many times saving has failed so far.
  final int failures;

  final Widget child;

  @override
  State<FeltFailure> createState() => _FeltFailureState();
}

class _FeltFailureState extends State<FeltFailure> {
  @override
  void initState() {
    super.initState();
    Haptics.refused();
  }

  @override
  void didUpdateWidget(FeltFailure oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.failures > oldWidget.failures) Haptics.refused();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
