import 'package:diya/shared/widgets/footer_message.dart';
import 'package:material_ui/material_ui.dart';

/// Tells that something could not be saved.
class SaveFailed extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) =>
      const FooterMessage('That could not be saved. Try again.');
}
