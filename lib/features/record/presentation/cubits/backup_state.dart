import 'package:diya/features/record/domain/entities/backup.dart';
import 'package:equatable/equatable.dart';

sealed class BackupState extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

/// Nothing is under way.
final class BackupIdle extends BackupState {
  const new({this.message});

  /// What went wrong last, for the owner.
  final String? message;

  @override
  List<Object?> get props => [message];
}

/// A backup is being made, shared, chosen, checked or restored.
final class BackupWorking extends BackupState {
  const new();
}

/// The owner has to say whether [backup] may replace everything.
final class BackupAsking extends BackupState {
  const new(this.backup);

  final Backup backup;

  @override
  List<Object?> get props => [backup];
}
