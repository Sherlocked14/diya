import 'package:diya/core/time/app_date.dart';
import 'package:intl/intl.dart';

final _format = DateFormat('d MMMM', 'en_US');

/// Writes [date] as "9 January".
String dayAndMonth(AppDate date) =>
    // In UTC, where no midnight is skipped by a clock change.
    _format.format(DateTime.utc(date.year, date.month, date.day));
