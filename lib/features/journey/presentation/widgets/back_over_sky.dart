import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/shared/widgets/diya_link.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The way back, at the top of a page that begins with the sky.
class BackOverSky extends StatelessWidget {
  const new({required this.onBack, super.key});

  final VoidCallback onBack;

  /// Status icons that can be read on the sky of [colors].
  static SystemUiOverlayStyle statusOver(DiyaColors colors) {
    // Only the hours of daylight are this bright.
    final isPale = colors.skyTop.computeLuminance() > 0.2;
    return (isPale ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light)
        .copyWith(statusBarColor: Colors.transparent);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Align(
      alignment: AlignmentDirectional.topStart,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.xl),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: context.colors.ink),
          child: DiyaLink(label: 'Back', onPressed: onBack),
        ),
      ),
    ),
  );
}
