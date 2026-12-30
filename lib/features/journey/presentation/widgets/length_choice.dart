import 'package:diya/core/theme/space.dart';
import 'package:diya/shared/haptics.dart';
import 'package:diya/shared/widgets/diya_option.dart';
import 'package:diya/shared/wording/time_sat.dart';
import 'package:material_ui/material_ui.dart';

/// Chooses how many minutes to sit, out of [lengths].
class LengthChoice extends StatelessWidget {
  const new({
    required this.lengths,
    required this.chosen,
    required this.onChosen,
    super.key,
  });

  final List<int> lengths;
  final int chosen;
  final ValueChanged<int> onChosen;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: Space.s,
    children: [
      for (final minutes in lengths)
        DiyaOption(
          label: timeSat(minutes),
          isSelected: minutes == chosen,
          onPressed: () {
            if (minutes == chosen) return;
            Haptics.tick();
            onChosen(minutes);
          },
        ),
    ],
  );
}
