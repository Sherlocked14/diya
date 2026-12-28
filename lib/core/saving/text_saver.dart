import 'dart:async';

/// Saves a text while it is being typed: when typing pauses, one save at a time
/// and in order, so that an old text never replaces a newer one.
class TextSaver {
  new({
    required String saved,
    required this.save,
    required this.onSettled,
    required this.onError,
  }) : _saved = saved,
       _typed = saved,
       _asked = saved;

  static const _pause = Duration(milliseconds: 500);

  final Future<void> Function(String text) save;

  /// Called after each save, whether it worked or not.
  final void Function() onSettled;

  /// Told why a save failed.
  final void Function(Object error, StackTrace stackTrace) onError;

  String _saved;
  String _typed;

  /// The text to save next, which may be older than what is being typed.
  String _asked;

  Timer? _untilPause;
  bool _isAsked = false;
  bool _isSaving = false;
  Future<void> _saving = Future.value();

  bool _hasFailed = false;

  /// Whether the last save failed.
  bool get hasFailed => _hasFailed;

  void changed(String text) {
    _typed = text;
    _untilPause?.cancel();
    _untilPause = Timer(_pause, () => unawaited(flush()));
  }

  /// Saves what has been typed without waiting for a pause.
  Future<void> flush() {
    _untilPause?.cancel();
    _asked = _typed;
    _isAsked = true;
    if (!_isSaving) _saving = _saveAsked();
    return _saving;
  }

  Future<void> _saveAsked() async {
    _isSaving = true;
    while (_isAsked) {
      _isAsked = false;
      final text = _asked;
      try {
        if (text != _saved) await save(text);
        _saved = text;
        _hasFailed = false;
      } on Object catch (error, stackTrace) {
        _hasFailed = true;
        onError(error, stackTrace);
      }
      onSettled();
    }
    _isSaving = false;
  }
}
