import 'dart:async';

import 'package:diya/core/screen/screen_awake.dart';
import 'package:flutter/services.dart';

/// Asks Android, in MainActivity.kt.
class ScreenAwakeImpl implements ScreenAwake {
  const new();

  static const _channel = MethodChannel('io.github.sherlocked14.diya/screen');

  @override
  void keep({required bool on}) => unawaited(_keep(on: on));

  Future<void> _keep({required bool on}) async {
    try {
      await _channel.invokeMethod<void>('keepOn', on);
    } on PlatformException {
      // The screen then sleeps as it always does, which harms nothing.
    } on MissingPluginException {
      // As above.
    }
  }
}
