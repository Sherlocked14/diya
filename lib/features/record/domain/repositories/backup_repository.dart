import 'dart:io';

import 'package:diya/core/result/result.dart';
import 'package:diya/features/record/domain/entities/backup.dart';

/// Carries everything the owner has recorded into a file and back. The message
/// of an [Err] is meant for the owner.
abstract interface class BackupRepository {
  /// Writes everything into one file, in place of those written before.
  Future<Result<File>> export();

  /// Reads [file] and makes sure that it can be restored. Changes nothing.
  Future<Result<Backup>> check(File file);

  /// Replaces everything with [backup], or changes nothing.
  Future<Result<void>> restore(Backup backup);
}
