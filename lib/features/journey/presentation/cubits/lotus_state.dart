import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:equatable/equatable.dart';

/// Another lamp's lotus that is opening. It has no name if a new plan has taken
/// that lamp away.
typedef OtherLotus = ({String? name});

sealed class LotusState extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

/// The plan, the progress or the sittings have not arrived yet.
final class LotusLoading extends LotusState {
  const new();
}

/// Something could not be read, and nothing has been shown yet.
final class LotusFailed extends LotusState {
  const new();
}

/// The day is not open, or has no such lamp, so there is nothing to do here.
final class LotusOver extends LotusState {
  const new();
}

sealed class LotusShown extends LotusState {
  const new({
    required this.lamp,
    this.isSaving = false,
    this.hasFailed = false,
    this.failures = 0,
  });

  /// The words beside the lamp on Today.
  final String lamp;

  final bool isSaving;

  /// Whether the last attempt to save failed.
  final bool hasFailed;

  /// How many times saving has failed so far.
  final int failures;

  @override
  List<Object?> get props => [lamp, isSaving, hasFailed, failures];
}

/// A bud, while the length is chosen.
final class LotusClosed extends LotusShown {
  const new({
    required super.lamp,
    required this.minutes,
    this.other,
    super.isSaving,
    super.hasFailed,
    super.failures,
  });

  /// The length chosen so far.
  final int minutes;

  final OtherLotus? other;

  @override
  List<Object?> get props => [...super.props, minutes, other];
}

final class LotusOpening extends LotusShown {
  const new({
    required super.lamp,
    required this.sitting,
    required this.minutesLeft,
    super.isSaving,
    super.hasFailed,
    super.failures,
  });

  final Sitting sitting;
  final int minutesLeft;

  @override
  List<Object?> get props => [...super.props, sitting, minutesLeft];
}

/// Paused before its end.
final class LotusResting extends LotusShown {
  const new({
    required super.lamp,
    required this.sitting,
    required this.minutesLeft,
    this.other,
    super.isSaving,
    super.hasFailed,
    super.failures,
  });

  final Sitting sitting;
  final int minutesLeft;
  final OtherLotus? other;

  @override
  List<Object?> get props => [...super.props, sitting, minutesLeft, other];
}

final class LotusOpen extends LotusShown {
  const new({
    required super.lamp,
    required this.sitting,
    required this.isLit,
    super.isSaving,
    super.hasFailed,
    super.failures,
  });

  final Sitting sitting;

  /// Whether the lamp is lit.
  final bool isLit;

  @override
  List<Object?> get props => [...super.props, sitting, isLit];
}
