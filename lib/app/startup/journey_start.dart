import 'dart:async';

import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The app's one reader of whether the journey has begun. It holds the last
/// good answer, so an error never looks like a journey that has not begun.
class JourneyStart {
  new(this._journey, {required this.onFirstAnswer, required this.onError}) {
    _lifecycle = AppLifecycleListener(onResume: _catchUp);
    _read();
  }

  static const _pause = Duration(seconds: 1);

  final JourneyRepository _journey;
  final VoidCallback onFirstAnswer;

  /// Told only of errors before the first answer.
  final void Function(Object error, StackTrace stackTrace) onError;

  late final AppLifecycleListener _lifecycle;
  StreamSubscription<JourneyProgress?>? _changes;
  Timer? _again;
  ValueNotifier<bool>? _hasBegun;
  bool _hasMissedChange = false;

  /// Null until the journey has been read once.
  ValueListenable<bool>? get hasBegun => _hasBegun;

  void _read() {
    unawaited(_changes?.cancel());
    _changes = _journey.watch().listen(_remember, onError: _keepLast);
  }

  void _remember(JourneyProgress? progress) {
    _hasMissedChange = false;
    _again?.cancel();
    final hasBegun = progress != null;
    if (_hasBegun case final known?) {
      known.value = hasBegun;
    } else {
      _hasBegun = ValueNotifier(hasBegun);
      onFirstAnswer();
    }
  }

  void _keepLast(Object error, StackTrace stackTrace) {
    if (_hasBegun == null) return onError(error, stackTrace);
    if (_hasMissedChange) return;
    _hasMissedChange = true;
    _again = Timer(_pause, _read);
  }

  void _catchUp() {
    if (!_hasMissedChange) return;
    _again?.cancel();
    _read();
  }

  void dispose() {
    _again?.cancel();
    _lifecycle.dispose();
    unawaited(_changes?.cancel());
    _hasBegun?.dispose();
  }
}
