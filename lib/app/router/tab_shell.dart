import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/shared/widgets/pressable.dart';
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
                  _Tab(
                    label: label,
                    isCurrent: i == _shell.currentIndex,
                    onPressed: () => _open(i),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  void _open(int i) =>
      _shell.goBranch(i, initialLocation: i == _shell.currentIndex);
}

class _Tab extends StatelessWidget {
  const new({
    required this.label,
    required this.isCurrent,
    required this.onPressed,
  });

  final String label;
  final bool isCurrent;
  final VoidCallback onPressed;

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
                color: isCurrent ? colors.gold : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s),
            child: Semantics(
              selected: isCurrent,
              child: Text(
                label,
                style: context.text.body.copyWith(
                  color: isCurrent ? colors.cream : colors.soft,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
