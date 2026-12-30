abstract interface class ScreenAwake {
  /// Whether the phone's screen stays on while the app is in front.
  void keep({required bool on});
}
