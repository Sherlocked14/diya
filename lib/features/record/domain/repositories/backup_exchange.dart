import 'dart:io';

/// How a backup leaves the phone and comes back. Everything but [removePicked]
/// throws if the phone cannot do it.
abstract interface class BackupExchange {
  /// Offers [file] to other apps, and ends when the owner is done with that.
  Future<void> share(File file);

  /// Lets the owner choose a file. Null if they chose none.
  Future<File?> pick();

  /// Removes the copies that [pick] made.
  Future<void> removePicked();
}
