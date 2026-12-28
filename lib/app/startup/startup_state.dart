import 'package:equatable/equatable.dart';

sealed class StartupState extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

final class StartupLoading extends StartupState {
  const new();
}

/// The plan or the journey could not be read, or did not answer in time.
final class StartupFailed extends StartupState {
  const new({required this.isRetrying});

  final bool isRetrying;

  @override
  List<Object?> get props => [isRetrying];
}

final class StartupReady extends StartupState {
  const new({required this.totalDays});

  final int totalDays;

  @override
  List<Object?> get props => [totalDays];
}
