import 'dart:async';

import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:flutter/widgets.dart';

/// Remembers whether the journey has begun, so that redirects can answer at
/// once, and tells the router when that changes.
///
/// It follows the journey only while something listens to it, so it stops when
/// the router is disposed.
class JourneyStart extends ChangeNotifier {
  new(this._journey);

  static const _retryAfter = Duration(seconds: 1);

  final JourneyRepository _journey;
  final _firstAnswer = Completer<bool>();
  StreamSubscription<JourneyProgress?>? _changes;
  AppLifecycleListener? _lifecycle;
  Timer? _retry;
  bool? _hasBegun;
  bool _hasMissedChange = false;

  /// Waits only while the journey has never been read. A journey that cannot be
  /// read is not one that has not begun.
  FutureOr<bool> get hasBegun => _hasBegun ?? _firstAnswer.future;

  @override
  void addListener(VoidCallback listener) {
    if (!hasListeners) {
      _lifecycle = AppLifecycleListener(onResume: _catchUp);
      _read();
    }
    super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (hasListeners) return;
    _retry?.cancel();
    _lifecycle?.dispose();
    unawaited(_changes?.cancel());
  }

  void _read() {
    _retry?.cancel();
    unawaited(_changes?.cancel());
    _changes = _journey.watch().listen(_remember, onError: _keepLast);
  }

  void _catchUp() {
    if (_hasMissedChange) _read();
  }

  void _remember(JourneyProgress? progress) {
    _hasMissedChange = false;
    _retry?.cancel();
    final hasBegun = progress != null;
    if (hasBegun == _hasBegun) return;
    _hasBegun = hasBegun;
    if (!_firstAnswer.isCompleted) _firstAnswer.complete(hasBegun);
    notifyListeners();
  }

  void _keepLast(Object _) {
    _hasMissedChange = true;
    // The page has nothing to show until the first answer.
    if (_hasBegun == null) {
      _retry?.cancel();
      _retry = Timer(_retryAfter, _read);
    }
  }
}
