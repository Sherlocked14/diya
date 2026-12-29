import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/shared/widgets/centred_page.dart';
import 'package:diya/shared/widgets/content_width.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:material_ui/material_ui.dart';

/// Shown when the progress could not be read and there is nothing else to show.
class UnreadablePage extends StatelessWidget {
  const new({required this.onRetry, super.key});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => CentredPage(
    children: [
      ContentWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Your progress could not be read. Nothing has been changed.',
              style: context.text.body,
            ),
            const SizedBox(height: Space.xl),
            DiyaButton(label: 'Try again', onPressed: onRetry),
          ],
        ),
      ),
    ],
  );
}
