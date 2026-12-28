import 'package:material_ui/material_ui.dart';

extension ResolvedTextStyle on TextStyle {
  /// This style with everything a [Text] in [context] adds to it, so that text
  /// can be measured exactly as it will be drawn.
  TextStyle resolvedIn(BuildContext context) => DefaultTextStyle.of(context)
      .style
      .merge(this)
      .merge(
        TextStyle(
          fontWeight: MediaQuery.boldTextOf(context) ? FontWeight.bold : null,
          height: MediaQuery.maybeLineHeightScaleFactorOverrideOf(context),
          letterSpacing: MediaQuery.maybeLetterSpacingOverrideOf(context),
          wordSpacing: MediaQuery.maybeWordSpacingOverrideOf(context),
        ),
      );
}
