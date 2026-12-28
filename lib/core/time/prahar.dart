/// The eight three-hour watches of a day, each with its own raga.
enum Prahar {
  malkauns('Malkauns, the raga of midnight'),
  lalit('Lalit, before the sun'),
  bhairav('Bhairav, the raga of dawn'),
  todi('Todi, for late morning'),
  sarang('Sarang, for the high sun'),
  bhimpalasi('Bhimpalasi, for the long afternoon'),
  yaman('Yaman, the raga of evening'),
  bihag('Bihag, for the settled night');

  new(this.caption);

  /// The watch that the local time [local] falls in.
  static Prahar at(DateTime local) => values[local.hour ~/ _hours];

  static const _hours = 3;

  final String caption;
}
