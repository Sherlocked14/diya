import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/shared/widgets/centred_page.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:material_ui/material_ui.dart';

/// Shown instead of first launch when stored progress cannot be read, so the
/// owner never thinks it is gone.
class StartupFailedPage extends StatelessWidget {
  const new({required this.onRetry, super.key});

  /// Null while it is trying again.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => CentredPage(
    children: [
      Semantics(
        header: true,
        child: Text(
          'Diya could not open your progress',
          style: context.text.title,
        ),
      ),
      const SizedBox(height: Space.m),
      Text(
        'Nothing has been changed. Try again, or restart your phone.',
        style: context.text.body,
      ),
      const SizedBox(height: Space.xl),
      DiyaButton(label: 'Try again', onPressed: onRetry),
    ],
  );
}
