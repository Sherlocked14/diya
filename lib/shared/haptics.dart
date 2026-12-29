import 'dart:async';

import 'package:flutter/services.dart';

/// What a vibration means. The phone's own setting for touch vibrations decides
/// whether any of them is felt.
abstract final class Haptics {
  /// One step was moved.
  static void tick() => unawaited(HapticFeedback.selectionClick());

  /// One thing is done.
  static void light() => unawaited(HapticFeedback.lightImpact());

  /// Something whole is complete. Silent before Android 11.
  static void finished() => unawaited(HapticFeedback.successNotification());

  /// Something was not saved. Silent before Android 11.
  static void refused() => unawaited(HapticFeedback.errorNotification());
}
