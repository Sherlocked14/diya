import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Gives the test a screen of [size], and the owner's phone settings.
void setScreen(
  WidgetTester tester,
  Size size, {
  double textScale = 1,
  bool reduceMotion = false,
}) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  setReduceMotion(tester, on: reduceMotion);
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
}

void setReduceMotion(WidgetTester tester, {required bool on}) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: on);
}
