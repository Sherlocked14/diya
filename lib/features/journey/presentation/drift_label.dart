import 'package:diya/features/journey/presentation/number_word.dart';

/// Says how far the journey is behind the calendar, or ahead of it when
/// [drift] is negative.
String driftLabel(int drift) {
  if (drift == 0) return 'On time';
  final days = drift.abs();
  final unit = days == 1 ? 'day' : 'days';
  return '${numberWord(days)} $unit ${drift > 0 ? 'behind' : 'ahead'}';
}
