import 'package:diya/features/journey/domain/entities/lotus.dart';
import 'package:diya/shared/wording/counted.dart';
import 'package:equatable/equatable.dart';

sealed class PondState extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

/// The plan, the progress or the sittings have not arrived yet.
final class PondLoading extends PondState {
  const new();
}

/// Something could not be read, and nothing has been shown yet.
final class PondFailed extends PondState {
  const new();
}

final class PondReady extends PondState {
  const new(this.days);

  /// The days with a lotus, the newest first.
  final List<PondDay> days;

  int get count => days.fold(0, (sum, day) => sum + day.lotuses.length);

  /// The minutes of all [days] together.
  int get minutes => days.fold(0, (sum, day) => sum + day.minutes);

  @override
  List<Object?> get props => [days];
}

/// The lotuses of one day, in the order they were begun.
class PondDay extends Equatable {
  const new({
    required this.day,
    required this.title,
    required this.minutes,
    required this.lotuses,
  });

  final int day;

  /// Null if no plan knows the day any more.
  final String? title;

  /// The time of the day, as Today counts it.
  final int minutes;

  final List<PondLotus> lotuses;

  @override
  List<Object?> get props => [day, title, minutes, lotuses];
}

class PondLotus extends Equatable {
  const new({required this.lotus, required this.lamp});

  final Lotus lotus;

  /// What it was sat with. Null if no plan knows the lamp any more.
  final String? lamp;

  /// Says which one it is, as "45 minutes with Build the login screen".
  String get words {
    final length = counted(lotus.length.inMinutes, 'minute');
    return [
      if (!lotus.isOpen) '${lotus.kept.inMinutes} of',
      length,
      if (lamp != null) 'with $lamp',
    ].join(' ');
  }

  @override
  List<Object?> get props => [lotus, lamp];
}
