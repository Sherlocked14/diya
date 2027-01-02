import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// The slow clock that water, mist and flames drift by. It rests while it is
/// covered, out of sight, or the phone asks for less motion.
class SlowClock extends StatefulWidget {
  const new({required this.builder, super.key});

  /// Given the seconds so far. Listen to them only where something is drawn.
  final Widget Function(BuildContext context, ValueListenable<double> seconds)
  builder;

  @override
  State<SlowClock> createState() => _SlowClockState();
}

class _SlowClockState extends State<SlowClock> {
  /// Slow enough to be calm. A timer, because a ticker would have the phone
  /// draw at its full speed even when nothing has moved.
  static const _beat = Duration(milliseconds: 33);

  final _seconds = ValueNotifier<double>(0);
  Timer? _clock;
  late final AppLifecycleListener _lifecycle;
  bool _isStill = false;
  bool _isShown = true;
  bool _isAppShown = true;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () => _setAppShown(isShown: false),
      onShow: () => _setAppShown(isShown: true),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isStill = MediaQuery.disableAnimationsOf(context);
    _isShown = TickerMode.valuesOf(context).enabled;
    if (_isStill) _seconds.value = 0;
    _runOrRest();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _lifecycle.dispose();
    _seconds.dispose();
    super.dispose();
  }

  void _setAppShown({required bool isShown}) {
    _isAppShown = isShown;
    _runOrRest();
  }

  void _runOrRest() {
    _clock?.cancel();
    if (_isStill || !_isShown || !_isAppShown) return;
    _clock = Timer.periodic(
      _beat,
      (_) => _seconds.value += _beat.inMilliseconds / 1000,
    );
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _seconds);
}
