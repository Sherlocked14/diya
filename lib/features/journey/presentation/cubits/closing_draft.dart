import 'package:equatable/equatable.dart';

/// What has been chosen and typed for closing a day.
class ClosingDraft extends Equatable {
  const new({required this.line, this.hours});

  /// Null until the owner chooses them.
  final int? hours;
  final String line;

  @override
  List<Object?> get props => [hours, line];
}
