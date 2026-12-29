import 'dart:io';

/// The last plan that was downloaded, kept for the next start.
class PlanFileCache {
  const new(this._folder);

  static const _name = 'plan.json';

  final Future<Directory> Function() _folder;

  /// Null if nothing has been kept yet.
  Future<String?> read() async {
    final file = await _file();
    return file.existsSync() ? await file.readAsString() : null;
  }

  /// Replaces the file in one step, so that a crash leaves the old one whole.
  Future<void> write(String json) async {
    final file = await _file();
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(json, flush: true);
    await temporary.rename(file.path);
  }

  Future<File> _file() async => File('${(await _folder()).path}/$_name');
}
