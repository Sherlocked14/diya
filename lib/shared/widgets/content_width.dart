import 'package:material_ui/material_ui.dart';

/// Keeps [child] in the middle of a wide screen, and narrow enough to read.
class ContentWidth extends StatelessWidget {
  const new({required this.child, super.key});

  static const _widest = 480.0;

  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _widest),
      child: child,
    ),
  );
}
