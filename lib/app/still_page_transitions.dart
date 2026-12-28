import 'package:material_ui/material_ui.dart';

/// Changes pages at once, for when motion is reduced.
class StillPageTransitions extends PageTransitionsBuilder {
  const new();

  static const theme = PageTransitionsTheme(
    builders: {TargetPlatform.android: StillPageTransitions()},
  );

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
