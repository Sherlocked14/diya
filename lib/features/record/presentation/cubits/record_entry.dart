import 'package:equatable/equatable.dart';

/// One closed day in the diary.
class RecordEntry extends Equatable {
  const new({
    required this.day,
    required this.title,
    required this.hours,
    required this.line,
  });

  final int day;
  final String title;
  final int hours;

  /// May be empty.
  final String line;

  @override
  List<Object?> get props => [day, title, hours, line];
}
