import 'package:diya/core/theme/space.dart';
import 'package:material_ui/material_ui.dart';

/// A page with its content in the middle, which scrolls when it does not fit.
class CentredPage extends StatelessWidget {
  const new({
    required this.children,
    this.top = Space.l,
    this.footer,
    super.key,
  });

  /// The least room above the content.
  final double top;

  final List<Widget> children;

  /// Stays below the part that scrolls.
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      Space.xl,
                      top,
                      Space.xl,
                      Space.l,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: children,
                    ),
                  ),
                ),
              ),
            ),
          ),
          ?footer,
        ],
      ),
    ),
  );
}
