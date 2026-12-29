import 'dart:async';

/// What the owner last asked of each switch on a screen, until the saved values
/// show it. A quick second tap then flips the first one, not what is saved.
class ToggleWishes<K extends Object> {
  new({required this.onSettled, required this.onError});

  /// Called after each save, whether it worked or not.
  final void Function() onSettled;

  /// Told why a save failed.
  final void Function(Object error, StackTrace stackTrace) onError;

  final Map<K, _Wish> _wishes = {};

  K? _failed;
  int _failures = 0;

  /// The switch whose last save failed, until a later one works.
  K? get failed => _failed;

  /// The last wish for [key], or [saved] when there is none.
  bool wished(K key, {required bool saved}) => _wishes[key]?.isOn ?? saved;

  /// Flips the last wish for [key], or what [isOn] says is saved when there is
  /// none. Starts to [save] it, and returns whether that turns it on.
  bool flip(
    K key, {
    required bool Function() isOn,
    required Future<void> Function(bool isOn) save,
  }) {
    final wish = _Wish(isOn: !(_wishes[key]?.isOn ?? isOn()));
    _wishes[key] = wish;
    unawaited(_save(key, wish, isOn, save));
    return wish.isOn;
  }

  /// Call this when new saved values arrive.
  void forgetSaved() => _wishes.removeWhere((_, wish) => wish.isSaved);

  Future<void> _save(
    K key,
    _Wish wish,
    bool Function() isOn,
    Future<void> Function(bool isOn) save,
  ) async {
    final failuresBefore = _failures;
    try {
      await save(wish.isOn);
      wish.isSaved = true;
      // A save that was already under way says nothing about a later failure.
      if (_failures == failuresBefore) _failed = null;
      // Two taps can leave everything as it was, and then no news follows. A
      // wish left behind would turn the next tap around.
      if (isOn() == wish.isOn) _forget(key, wish);
    } on Object catch (error, stackTrace) {
      _failures++;
      _failed = key;
      _forget(key, wish);
      onError(error, stackTrace);
    }
    onSettled();
  }

  /// Forgets [wish] unless a later tap has replaced it.
  void _forget(K key, _Wish wish) {
    if (_wishes[key] == wish) _wishes.remove(key);
  }
}

/// One tap on a switch.
class _Wish {
  new({required this.isOn});

  final bool isOn;
  bool isSaved = false;
}
