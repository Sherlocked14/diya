import 'dart:async';

import 'package:diya/core/bell/bell.dart';
import 'package:flutter/services.dart';

/// Asks Android, in MainActivity.kt.
class BellImpl implements Bell {
  static const _channel = MethodChannel('io.github.sherlocked14.diya/bell');

  late final _taps = StreamController<BellPlace>.broadcast(
    onListen: () {
      _channel.setMethodCallHandler((_) => _takeTapped());
      unawaited(_takeTapped());
    },
  );

  @override
  Stream<BellPlace> get taps => _taps.stream;

  @override
  void ringAt(
    DateTime time, {
    required String title,
    required String text,
    required BellPlace place,
  }) => _send('ringAt', {
    'at': time.millisecondsSinceEpoch,
    'title': title,
    'text': text,
    ..._toMap(place),
  });

  @override
  void cancel() => _send('cancel');

  @override
  void ask() => _send('ask');

  @override
  void mute(BellPlace place) => _send('mute', _toMap(place));

  @override
  void unmute(BellPlace place) => _send('unmute', _toMap(place));

  /// Android keeps a tap until it is taken, and gives it only once.
  Future<void> _takeTapped() async {
    if (!_taps.hasListener) return;
    if (await _invoke('takeTapped') case {
      'day': final int day,
      'targetId': final String targetId,
    }) {
      _taps.add((day: day, targetId: targetId));
    }
  }

  void _send(String method, [Object? arguments]) =>
      unawaited(_invoke(method, arguments));

  Future<Object?> _invoke(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<Object>(method, arguments);
    } on PlatformException {
      // The lotus opens without a bell too.
      return null;
    } on MissingPluginException {
      // As above.
      return null;
    }
  }

  static Map<String, Object> _toMap(BellPlace place) => {
    'day': place.day,
    'targetId': place.targetId,
  };
}
