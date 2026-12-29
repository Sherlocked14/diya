import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/shared/haptics.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:material_ui/material_ui.dart';

/// Chooses a number, one step at a time.
class DiyaStepper extends StatelessWidget {
  const new({
    required this.value,
    required this.valueLabel,
    required this.lessLabel,
    required this.moreLabel,
    required this.onLess,
    required this.onMore,
    super.key,
  });

  final int value;

  /// What a screen reader says for [value], and for each button.
  final String valueLabel;
  final String lessLabel;
  final String moreLabel;

  /// Null when [value] cannot be lower.
  final VoidCallback? onLess;

  /// Null when [value] cannot be higher.
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _StepButton(sign: '−', label: lessLabel, onPressed: onLess),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.l),
        child: Semantics(
          liveRegion: true,
          child: Text(
            '$value',
            semanticsLabel: valueLabel,
            style: context.text.title,
          ),
        ),
      ),
      _StepButton(sign: '+', label: moreLabel, onPressed: onMore),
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
    onPressed: switch (onPressed) {
      null => null,
      final step => () {
        Haptics.tick();
        step();
      },
    },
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
