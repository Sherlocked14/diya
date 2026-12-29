import 'package:diya/shared/widgets/felt_failure.dart';
import 'package:diya/shared/widgets/footer_message.dart';
import 'package:material_ui/material_ui.dart';

/// Tells that something could not be saved.
class SaveFailed extends StatelessWidget {
  const new({required this.failures, super.key});

  /// How many times saving has failed so far.
  final int failures;

  @override
  Widget build(BuildContext context) => FeltFailure(
    failures: failures,
    child: const FooterMessage('That could not be saved. Try again.'),
  );
}
