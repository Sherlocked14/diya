import 'dart:async';

import 'package:diya/core/bell/bell.dart';

/// Remembers what the phone was asked to do, and is tapped by the test.
class FakeBell implements Bell {
  final _taps = StreamController<BellPlace>.broadcast(sync: true);

  /// Every call that sets or cancels the bell, in order.
  final List<Object> calls = [];

  int asks = 0;

  BellPlace? muted;

  bool get isListenedTo => _taps.hasListener;

  /// What the phone has set now.
  BellRing? get set => switch (calls.lastOrNull) {
    final BellRing ring => ring,
    _ => null,
  };

  void tap(BellPlace place) => _taps.add(place);

  @override
  void ringAt(
    DateTime time, {
    required String title,
    required String text,
    required BellPlace place,
  }) => calls.add((time: time, title: title, text: text, place: place));

  @override
  void cancel() => calls.add('cancel');

  @override
  void ask() => asks++;

  @override
  void mute(BellPlace place) => muted = place;

  @override
  void unmute(BellPlace place) {
    if (muted == place) muted = null;
  }

  @override
  Stream<BellPlace> get taps => _taps.stream;
}

typedef BellRing = ({
  DateTime time,
  String title,
  String text,
  BellPlace place,
});
