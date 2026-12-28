import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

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
  const new({required this.hasBegun, required this.totalDays});

  /// Whether the journey has begun, from now on.
  final ValueListenable<bool> hasBegun;

  final int totalDays;

  @override
  List<Object?> get props => [hasBegun, totalDays];
}
