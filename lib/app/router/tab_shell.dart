import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/shared/haptics.dart';
import 'package:diya/shared/widgets/diya_option.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The current tab, with the four tabs under it.
class TabShell extends StatelessWidget {
  const new(this._shell, {super.key});

  static const _labels = ['Today', 'Plan', 'Goals', 'Record'];

  // Larger than this, the four no longer fit side by side on a narrow phone.
  static const _maxTextScale = 1.4;

  final StatefulNavigationShell _shell;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: _shell,
    bottomNavigationBar: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.xl,
          vertical: Space.s,
        ),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: _maxTextScale,
          child: SizedBox(
            width: double.infinity,
            // A row unless bold text or another font makes the tabs too wide.
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                for (final (i, label) in _labels.indexed)
                  DiyaOption(
                    label: label,
                    isSelected: i == _shell.currentIndex,
                    otherColor: context.colors.soft,
                    onPressed: () => openTab(_shell, i),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Opens tab [i], or its first page if it is open already.
void openTab(StatefulNavigationShell shell, int i) {
  final isCurrent = i == shell.currentIndex;
  if (!isCurrent) Haptics.tick();
  shell.goBranch(i, initialLocation: isCurrent);
}
