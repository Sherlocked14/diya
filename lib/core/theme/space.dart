/// The gaps between things on a screen.
abstract final class Space {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 16;
  static const double l = 24;
  static const double xl = 32;

  /// Above everything on a page. It scrolls with the page, or Urdu letters,
  /// which rise above their own line, would be cut.
  static const double pageTop = 44;
}
