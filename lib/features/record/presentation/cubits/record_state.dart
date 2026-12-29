import 'package:diya/features/journey/domain/entities/journey_status.dart';
import 'package:diya/features/record/presentation/cubits/record_entry.dart';
import 'package:equatable/equatable.dart';

sealed class RecordState extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

/// The plan or the progress has not arrived yet.
final class RecordLoading extends RecordState {
  const new();
}

/// The progress could not be read, and nothing has been shown yet.
final class RecordFailed extends RecordState {
  const new();
}

final class RecordReady extends RecordState {
  const new({required this.entries, required this.status});

  /// The days closed in the app, the newest first.
  final List<RecordEntry> entries;

  final JourneyStatus status;

  /// The hours of all [entries] together.
  int get hours => entries.fold(0, (sum, entry) => sum + entry.hours);

  @override
  List<Object?> get props => [entries, status];
}
