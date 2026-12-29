import 'dart:io';

import 'package:diya/features/record/domain/repositories/backup_exchange.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

class BackupExchangeImpl implements BackupExchange {
  const new();

  @override
  Future<void> share(File file) => SharePlus.instance.share(
    ShareParams(files: [XFile(file.path, mimeType: 'application/json')]),
  );

  // Any file, because Android hides a .json file whose type it does not know.
  @override
  Future<File?> pick() async => switch (await FilePicker.pickFile()) {
    null => null,
    final picked => File(picked.path!),
  };

  @override
  Future<void> removePicked() async {
    try {
      await FilePicker.clearTemporaryFiles();
    } on Object {
      // Android empties that folder too, when it needs the room.
    }
  }
}
