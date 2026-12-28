import 'dart:async';

/// Saves a text while it is being typed, each time typing pauses.
///
/// A new text is sent without waiting for the save before it, so that whoever
/// reads next finds the newest one. [save] has to keep the texts in order.
class TextSaver {
  new({
    required String saved,
    required this.save,
    required this.onSettled,
    required this.onError,
  }) : _typed = saved,
       _sent = saved;

  static const _pause = Duration(milliseconds: 500);

  final Future<void> Function(String text) save;

  /// Called after each save, whether it worked or not.
  final void Function() onSettled;

  /// Told why a save failed.
  final void Function(Object error, StackTrace stackTrace) onError;

  String _typed;

  /// The newest text sent, or null if its save failed.
  String? _sent;

  int _sends = 0;
  Timer? _untilPause;
  Future<void> _allSent = Future.value();

  bool _hasFailed = false;

  /// Whether the newest save failed. It keeps its value while one is running.
  bool get hasFailed => _hasFailed;

  void changed(String text) {
    _typed = text;
    _untilPause?.cancel();
    _untilPause = Timer(_pause, () => unawaited(flush()));
  }

  /// Sends what has been typed without waiting for a pause. Completes when
  /// everything sent so far has finished.
  Future<void> flush() {
    _untilPause?.cancel();
    if (_typed != _sent) {
      _allSent = Future.wait([_allSent, _send(_sent = _typed, ++_sends)]);
    }
    return _allSent;
  }

  Future<void> _send(String text, int number) async {
    // Only the newest save says whether what was typed is safe.
    bool isNewest() => number == _sends;
    try {
      await save(text);
      if (isNewest()) _hasFailed = false;
    } on Object catch (error, stackTrace) {
      if (isNewest()) {
        _hasFailed = true;
        _sent = null;
      }
      onError(error, stackTrace);
    }
    onSettled();
  }
}
