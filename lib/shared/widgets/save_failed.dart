import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/shared/widgets/content_width.dart';
import 'package:material_ui/material_ui.dart';

/// Stands below the scrolling part of a page, so it is in sight from everywhere
/// on it and moves nothing.
class SaveFailed extends StatelessWidget {
  const new({super.key});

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
          child: Text(
            'That could not be saved. Try again.',
            style: context.text.body,
          ),
        ),
      ),
    ),
  );
}
