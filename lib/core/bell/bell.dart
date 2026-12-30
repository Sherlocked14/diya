/// The lotus that a bell rings for.
typedef BellPlace = ({int day, String targetId});

/// Rings once, also while the app is closed.
abstract interface class Bell {
  /// Sets the bell in place of any other. Tapping what the phone shows then
  /// leads to [place].
  void ringAt(
    DateTime time, {
    required String title,
    required String text,
    required BellPlace place,
  });

  /// Also takes away what the last bell has shown.
  void cancel();

  /// Asks for leave to show notifications, unless the owner has answered.
  void ask();

  /// While the app is in front, the bell for [place] makes no sound and shows
  /// nothing. Only one place is muted at a time.
  void mute(BellPlace place);

  /// Does nothing if another place has been muted since.
  void unmute(BellPlace place);

  /// Every bell that is tapped, also the one that started the app.
  Stream<BellPlace> get taps;
}
