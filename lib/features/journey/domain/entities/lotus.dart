import 'package:equatable/equatable.dart';

/// What one sitting leaves in the pond, with all its pauses.
class Lotus extends Equatable {
  const new({
    required this.day,
    required this.targetId,
    required this.length,
    required this.kept,
  });

  final int day;
  final String targetId;

  /// The length that was set.
  final Duration length;

  /// What was sat in all, also before a pause.
  final Duration kept;

  /// From 0, a bud, to 1, open.
  double get openness =>
      (kept.inMicroseconds / length.inMicroseconds).clamp(0, 1);

  bool get isOpen => kept >= length;

  @override
  List<Object?> get props => [day, targetId, length, kept];
}
