import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/shared/widgets/content_width.dart';
import 'package:material_ui/material_ui.dart';

/// Tells of a failure. It stands below the scrolling part of a page, so it is
/// in sight from everywhere on it and moves nothing.
class FooterMessage extends StatelessWidget {
  const new(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => ContentWidth(
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.xl,
        vertical: Space.s,
      ),
      child: SizedBox(
        width: double.infinity,
        child: Semantics(
          liveRegion: true,
          child: Text(text, style: context.text.body),
        ),
      ),
    ),
  );
}
