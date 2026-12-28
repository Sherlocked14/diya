import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:material_ui/material_ui.dart';

/// Chooses a day, one step at a time.
class DayStepper extends StatelessWidget {
  const new({
    required this.day,
    required this.onEarlier,
    required this.onLater,
    super.key,
  });

  final int day;

  /// Null when there is no earlier day.
  final VoidCallback? onEarlier;

  /// Null when there is no later day.
  final VoidCallback? onLater;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _StepButton(sign: '−', label: 'Earlier day', onPressed: onEarlier),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.l),
        child: Semantics(
          liveRegion: true,
          child: Text(
            '$day',
            semanticsLabel: 'Day $day',
            style: context.text.title,
          ),
        ),
      ),
      _StepButton(sign: '+', label: 'Later day', onPressed: onLater),
    ],
  );
}

class _StepButton extends StatelessWidget {
  const new({required this.sign, required this.label, required this.onPressed});

  final String sign;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onPressed,
    radius: Pressable.minSize / 2,
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: context.colors.gold),
      ),
      child: SizedBox.square(
        dimension: Pressable.minSize,
        child: Center(
          child: Text(
            sign,
            semanticsLabel: label,
            style: context.text.title,
            // A sign in a circle of fixed size, not something to read.
            textScaler: TextScaler.noScaling,
          ),
        ),
      ),
    ),
  );
}
