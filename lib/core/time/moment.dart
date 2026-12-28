import 'package:diya/core/time/app_date.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:equatable/equatable.dart';

/// The parts of the current time that change what the app shows.
final class Moment extends Equatable {
  const new(this.prahar, this.today);

  /// The moment that the local time [local] falls in.
  factory at(DateTime local) => Moment(Prahar.at(local), AppDate.of(local));

  final Prahar prahar;
  final AppDate today;

  @override
  List<Object?> get props => [prahar, today];
}
