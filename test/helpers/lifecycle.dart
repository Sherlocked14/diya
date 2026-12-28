import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sends the app to the background and brings it back to the front.
void leaveAndComeBack(WidgetTester tester) => [
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
  AppLifecycleState.hidden,
  AppLifecycleState.inactive,
  AppLifecycleState.resumed,
].forEach(tester.binding.handleAppLifecycleStateChanged);
