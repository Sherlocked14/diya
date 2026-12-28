const _words = [
  'One',
  'Two',
  'Three',
  'Four',
  'Five',
  'Six',
  'Seven',
  'Eight',
  'Nine',
];

/// Says how far the journey is behind the calendar, or ahead of it when
/// [drift] is negative.
String driftLabel(int drift) {
  if (drift == 0) return 'On time';
  final days = drift.abs();
  final count = days <= _words.length ? _words[days - 1] : '$days';
  final unit = days == 1 ? 'day' : 'days';
  return '$count $unit ${drift > 0 ? 'behind' : 'ahead'}';
}
