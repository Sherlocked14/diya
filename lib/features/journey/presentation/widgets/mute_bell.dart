import 'package:diya/core/bell/bell.dart';
import 'package:flutter/widgets.dart';

/// Keeps the bell for [place] silent while [isOn], for as long as [child] is
/// shown. The [place] never changes.
class MuteBell extends StatefulWidget {
  const new({
    required this.bell,
    required this.place,
    required this.isOn,
    required this.child,
    super.key,
  });

  final Bell bell;
  final BellPlace place;
  final bool isOn;
  final Widget child;

  @override
  State<MuteBell> createState() => _MuteBellState();
}

class _MuteBellState extends State<MuteBell> {
  @override
  void initState() {
    super.initState();
    if (widget.isOn) widget.bell.mute(widget.place);
  }

  @override
  void didUpdateWidget(MuteBell old) {
    super.didUpdateWidget(old);
    if (widget.isOn == old.isOn) return;
    widget.isOn
        ? widget.bell.mute(widget.place)
        : widget.bell.unmute(widget.place);
  }

  @override
  void dispose() {
    if (widget.isOn) widget.bell.unmute(widget.place);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
