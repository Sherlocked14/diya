import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// One part of a page, under its own heading.
class PageSection extends StatelessWidget {
  const new(this.title, this.children, {super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.l),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: context.text.section),
        ),
        const SizedBox(height: Space.s),
        ...children,
      ],
    ),
  );
}
