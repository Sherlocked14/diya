import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:material_ui/material_ui.dart';

/// One of a few choices beside each other. A line under it marks the chosen
/// one.
class DiyaOption extends StatelessWidget {
  const new({
    required this.label,
    required this.isSelected,
    required this.onPressed,
    this.otherColor,
    super.key,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onPressed;

  /// The colour of the text while it is not chosen, or null for the usual one.
  final Color? otherColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Pressable(
      onPressed: onPressed,
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: isSelected ? colors.gold : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s),
            child: Semantics(
              selected: isSelected,
              child: Text(
                label,
                style: context.text.body.copyWith(
                  color: isSelected ? colors.cream : otherColor ?? colors.cream,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
