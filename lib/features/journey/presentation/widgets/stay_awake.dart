import 'package:diya/core/screen/screen_awake.dart';
import 'package:flutter/widgets.dart';

/// Keeps the phone's screen on while [isOn], for as long as [child] is shown.
class StayAwake extends StatefulWidget {
  const new({
    required this.screen,
    required this.isOn,
    required this.child,
    super.key,
  });

  final ScreenAwake screen;
  final bool isOn;
  final Widget child;

  @override
  State<StayAwake> createState() => _StayAwakeState();
}

class _StayAwakeState extends State<StayAwake> {
  @override
  void initState() {
    super.initState();
    if (widget.isOn) widget.screen.keep(on: true);
  }

  @override
  void didUpdateWidget(StayAwake old) {
    super.didUpdateWidget(old);
    if (widget.isOn != old.isOn) widget.screen.keep(on: widget.isOn);
  }

  @override
  void dispose() {
    if (widget.isOn) widget.screen.keep(on: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
