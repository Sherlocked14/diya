import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Shows [child] in the app's theme, [width] wide and as high as it likes.
Future<void> pumpDiya(
  WidgetTester tester,
  Widget child, {
  Prahar prahar = Prahar.bhairav,
  double width = 360,
  double textScale = 1,
  bool reduceMotion = false,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = Size(width, 1600);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.of(prahar),
      themeAnimationDuration: Duration.zero,
      builder: (context, page) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: reduceMotion,
        ),
        child: page!,
      ),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(width: width, child: child),
        ),
      ),
    ),
  );
}

/// Whether anything on screen is still moving.
bool isMoving(WidgetTester tester) => tester.binding.transientCallbackCount > 0;
