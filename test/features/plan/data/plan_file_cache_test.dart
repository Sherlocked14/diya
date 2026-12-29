import 'dart:convert';
import 'dart:io';

import 'package:diya/features/plan/data/datasources/plan_file_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory folder;
  late File saved;
  late File temporary;
  late PlanFileCache cache;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('diya_plan_cache');
    addTearDown(() => folder.deleteSync(recursive: true));
    saved = File('${folder.path}/plan.json');
    temporary = File('${folder.path}/plan.json.tmp');
    cache = PlanFileCache(() async => folder);
  });

  test('nothing is there at first', () async {
    expect(await cache.read(), isNull);
  });

  test('what was written last is read, and nothing else is left', () async {
    await cache.write('first, and longer');
    await cache.write('दूसरा');
    expect(await cache.read(), 'दूसरा');
    expect(folder.listSync().map((file) => file.path), [saved.path]);
  });

  test('the new text is safe on the disk before it replaces the old', () async {
    final steps = <String>[];
    await IOOverrides.runZoned(
      () => cache.write('new'),
      createFile: (path) => _RecordedFile(path, steps),
    );
    expect(steps, [
      'write ${temporary.path}, flush: true',
      'rename ${temporary.path} to ${saved.path}',
    ]);
  });

  test('a crash before the rename loses nothing', () async {
    await cache.write('old');
    temporary.writeAsStringSync('new, but only ha');
    expect(await cache.read(), 'old');
    await cache.write('new');
    expect(await cache.read(), 'new');
  });

  test('a crash during the first write leaves nothing to read', () async {
    temporary.writeAsStringSync('only ha');
    expect(await cache.read(), isNull);
  });

  test('a write that fails half way leaves the old file whole', () async {
    await cache.write('old');
    // Nothing can be written where the temporary file belongs.
    Directory(temporary.path).createSync();
    await expectLater(cache.write('new'), throwsA(isA<FileSystemException>()));
    expect(await cache.read(), 'old');
  });

  test('a folder that may not be written to is told', () async {
    await cache.write('old');
    Process.runSync('chmod', ['500', folder.path]);
    addTearDown(() => Process.runSync('chmod', ['700', folder.path]));
    await expectLater(cache.write('new'), throwsA(isA<FileSystemException>()));
    expect(await cache.read(), 'old');
  });
}

/// Touches no disk, and writes down what it is asked to do.
class _RecordedFile extends Fake implements File {
  new(this.path, this._steps);

  @override
  final String path;

  final List<String> _steps;

  @override
  Future<File> writeAsString(
    String contents, {
    FileMode mode = FileMode.write,
    Encoding encoding = utf8,
    bool flush = false,
  }) async {
    _steps.add('write $path, flush: $flush');
    return this;
  }

  @override
  Future<File> rename(String newPath) async {
    _steps.add('rename $path to $newPath');
    return this;
  }
}
