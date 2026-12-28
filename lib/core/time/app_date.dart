import 'package:equatable/equatable.dart';

/// A calendar date as the app sees it: the day changes at 4 am, not midnight.
final class AppDate extends Equatable {
  const new(this.year, this.month, this.day);

  /// The app's date at the local time [local].
  factory of(DateTime local) {
    final date = AppDate(local.year, local.month, local.day);
    return local.hour < _newDayHour ? date.addDays(-1) : date;
  }

  /// Reads a date written by [iso], and throws a [FormatException] for
  /// anything else.
  factory parse(String iso) {
    final parsed = DateTime.parse(iso);
    final date = AppDate(parsed.year, parsed.month, parsed.day);
    // DateTime.parse turns 30 February into 2 March instead of refusing it.
    if (date.iso != iso) throw FormatException('Not a date', iso);
    return date;
  }

  static const _newDayHour = 4;

  final int year;
  final int month;
  final int day;

  /// This date as `yyyy-mm-dd`.
  String get iso => '${_pad(year, 4)}-${_pad(month, 2)}-${_pad(day, 2)}';

  /// Whole days from [other] to this date, negative if [other] is later.
  int daysSince(AppDate other) => _utc.difference(other._utc).inDays;

  AppDate addDays(int n) {
    final moved = DateTime.utc(year, month, day + n);
    return AppDate(moved.year, moved.month, moved.day);
  }

  bool isBefore(AppDate other) => daysSince(other) < 0;

  // UTC has no daylight saving, so every day is exactly 24 hours long.
  DateTime get _utc => DateTime.utc(year, month, day);

  static String _pad(int value, int width) =>
      value.toString().padLeft(width, '0');

  @override
  List<Object?> get props => [year, month, day];
}
