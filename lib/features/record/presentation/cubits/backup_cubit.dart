import 'package:diya/core/result/result.dart';
import 'package:diya/features/record/domain/entities/backup.dart';
import 'package:diya/features/record/domain/repositories/backup_exchange.dart';
import 'package:diya/features/record/domain/repositories/backup_repository.dart';
import 'package:diya/features/record/presentation/cubits/backup_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Takes a backup out of the app, or brings one in, one at a time.
class BackupCubit extends Cubit<BackupState> {
  /// Begins with [message], if there is something to tell already.
  new(this._backups, this._exchange, {required this.onRestore, String? message})
    : super(BackupIdle(message: message));

  final BackupRepository _backups;
  final BackupExchange _exchange;

  /// Told what to put in place of everything. This page does not outlive it.
  final void Function(Backup backup) onRestore;

  Future<void> export() async {
    if (state is! BackupIdle) return;
    emit(const BackupWorking());
    final next = await _export();
    if (!isClosed) emit(next);
  }

  Future<BackupState> _export() async {
    switch (await _backups.export()) {
      case Err(:final message):
        return BackupIdle(message: message);
      case Ok(value: final file):
        try {
          await _exchange.share(file);
          return const BackupIdle();
        } on Object {
          return const BackupIdle(
            message: 'The backup could not be shared. Try again.',
          );
        }
    }
  }

  /// Lets the owner choose a backup. If it is good, they are asked about it.
  Future<void> choose() async {
    if (state is! BackupIdle) return;
    emit(const BackupWorking());
    final next = await _choose();
    if (!isClosed) emit(next);
  }

  Future<BackupState> _choose() async {
    try {
      final file = await _exchange.pick();
      if (file == null) return const BackupIdle();
      return switch (await _backups.check(file)) {
        Ok(value: final backup) => BackupAsking(backup),
        Err(:final message) => BackupIdle(message: message),
      };
    } on Object {
      return const BackupIdle(
        message: 'That file could not be opened. Choose it again.',
      );
    } finally {
      await _exchange.removePicked();
    }
  }

  /// The owner's yes.
  void restore() {
    final asked = state;
    if (asked is! BackupAsking) return;
    emit(const BackupWorking());
    onRestore(asked.backup);
  }

  /// The owner's no.
  void cancel() {
    if (state is BackupAsking) emit(const BackupIdle());
  }
}
