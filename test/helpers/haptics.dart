import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const tick = 'HapticFeedbackType.selectionClick';
const light = 'HapticFeedbackType.lightImpact';
const finished = 'HapticFeedbackType.successNotification';
const refused = 'HapticFeedbackType.errorNotification';

/// The vibrations the phone is asked for from now on.
List<Object?> recordHaptics(WidgetTester tester) {
  final felt = <Object?>[];
  final messenger = tester.binding.defaultBinaryMessenger
    ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') felt.add(call.arguments);
      return null;
    });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return felt;
}
