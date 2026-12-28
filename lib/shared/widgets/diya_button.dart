import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:material_ui/material_ui.dart';

/// The one main action of a screen.
class DiyaButton extends StatelessWidget {
  const new({required this.label, required this.onPressed, super.key});

  static const _radius = 10.0;

  final String label;

  /// Null when the button is disabled.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Pressable(
      onPressed: onPressed,
      radius: _radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.gold,
          borderRadius: BorderRadius.circular(_radius),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            width: double.infinity,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: context.text.body.copyWith(
                color: colors.onGold,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
