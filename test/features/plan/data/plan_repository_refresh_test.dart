import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:diya/features/plan/data/datasources/plan_asset_source.dart';
import 'package:diya/features/plan/data/datasources/plan_file_cache.dart';
import 'package:diya/features/plan/data/datasources/plan_remote_source.dart';
import 'package:diya/features/plan/data/repositories/plan_repository_impl.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_network.dart';
import '../../../helpers/fake_repositories.dart';
import '../../../helpers/plan_json.dart';

const _full = FileSystemException('write failed', '', OSError('No space', 28));

void main() {
  late FakeNetwork network;
  late _MemoryCache cache;
  late List<Plan> shown;
  late List<Object> errors;

  setUp(() {
    network = FakeNetwork();
    cache = _MemoryCache();
  });

  /// A new start of the app, with [bundle] inside it.
  PlanRepositoryImpl start({
    String? bundle,
    PlanFileCache? files,
    AssetBundle? assets,
  }) {
    final repository = PlanRepositoryImpl(
      PlanAssetSource(assets ?? _TextBundle(bundle ?? planText(1))),
      files ?? cache,
      PlanRemoteSource(network.createDio),
    );
    shown = [];
    errors = [];
    final changes = repository.watch().listen(shown.add, onError: errors.add);
    addTearDown(changes.cancel);
    return repository;
  }

  Future<PlanRepositoryImpl> loaded({
    String? bundle,
    PlanFileCache? files,
  }) async {
    final repository = start(bundle: bundle, files: files);
    await repository.load();
    await pumpEventQueue();
    return repository;
  }

  List<int> revisions() => [for (final plan in shown) plan.revision];

  Directory temporaryFolder() {
    final folder = Directory.systemTemp.createTempSync('diya_refresh');
    addTearDown(() => folder.deleteSync(recursive: true));
    return folder;
  }

  group('loading', () {
    for (final (name, bundle, saved, used) in [
      ('a newer cached plan beats the bundled one', 1, 2, 'cached'),
      ('a newer bundled plan beats an older cached one', 3, 2, 'bundled'),
      ('the bundled plan wins at the same revision', 2, 2, 'bundled'),
    ]) {
      test(name, () async {
        String text(int revision, String title) => planText(
          revision,
          (json) => objects(json, 'days').first['title'] = title,
        );
        cache.saved = text(saved, 'cached');
        await loaded(bundle: text(bundle, 'bundled'));
        expect(shown.single.day(1).title, used);
      });
    }

    for (final (name, saved) in [
      ('damaged', planText(2).substring(0, 400)),
      ('empty', ''),
      ('breaks a rule', planText(2, (json) => json['formatVersion'] = 2)),
      (
        'lacks a day',
        planText(2, (json) => objects(json, 'days').removeLast()),
      ),
    ]) {
      test('a cache that is $name falls back to the bundled plan', () async {
        cache.saved = saved;
        await loaded();
        expect(revisions(), [1]);
      });
    }

    test('so does one that is not text, or cannot be read', () async {
      final folder = temporaryFolder();
      final file = File('${folder.path}/plan.json')
        ..writeAsBytesSync([0xC3, 0x28]);
      await loaded(files: PlanFileCache(() async => folder));
      expect(revisions(), [1]);

      file.deleteSync();
      Directory(file.path).createSync();
      await loaded(files: PlanFileCache(() async => folder));
      expect(revisions(), [1]);

      await loaded(files: PlanFileCache(() => throw MissingPluginException()));
      expect(revisions(), [1]);
    });

    test('a slow cache holds up the start for two seconds at most', () {
      fakeAsync((async) {
        cache.onRead = () => Completer<String?>().future;
        unawaited(start().load());
        async.elapse(const Duration(milliseconds: 1999));
        expect(shown, isEmpty);
        async.elapse(const Duration(milliseconds: 1));
        expect(revisions(), [1]);
      });
    });

    test('a broken bundle does not matter while the cache is good', () async {
      cache.saved = planText(2);
      await loaded(bundle: 'not a plan');
      expect(revisions(), [2]);
    });

    test('nor does one that throws an error', () async {
      cache.saved = planText(2);
      await start(assets: _BrokenBundle()).load();
      await pumpEventQueue();
      expect(revisions(), [2]);
    });

    test('an error from the cache falls back to the bundled plan', () async {
      cache.onRead = () => throw StateError('broken');
      await loaded();
      expect(revisions(), [1]);
    });

    test('a broken bundle and a damaged cache are an error', () async {
      cache.saved = 'damaged';
      await expectLater(start(bundle: 'not a plan').load(), throwsStateError);
      expect(shown, isEmpty);
    });
  });

  group('refreshing', () {
    test('a newer valid plan is used and kept for next time', () async {
      final folder = temporaryFolder();
      final files = PlanFileCache(() async => folder);
      network.serve(planText(2));
      await (await loaded(files: files)).refresh();
      await pumpEventQueue();
      expect(revisions(), [1, 2]);

      network.answer = null;
      await (await loaded(files: files)).refresh();
      await pumpEventQueue();
      expect(revisions(), [2]);
    });

    Future<ResponseBody> text(String text, [int status = 200]) async =>
        ResponseBody.fromString(text, status);

    for (final (name, answer) in <(String, Future<ResponseBody> Function()?)>[
      ('no network', null),
      ('a timeout', () => throw TimeoutException('too slow')),
      ('404', () => text(planText(2), 404)),
      ('500', () => text(planText(2), 500)),
      ('304', () => text('', 304)),
      ('an empty body', () => text('')),
      ('broken JSON', () => text(planText(2).substring(0, 900))),
      ('HTML instead of JSON', () => text('<!doctype html><p>Sign in</p>')),
      ('a list', () => text('[]')),
      (
        '22 days',
        () => text(planText(2, (json) => objects(json, 'days').removeLast())),
      ),
      (
        'a repeated ID',
        () => text(
          planText(2, (json) {
            final targets = objects(objects(json, 'days').first, 'targets');
            targets[1]['id'] = targets[0]['id'];
          }),
        ),
      ),
      (
        'a higher format version',
        () => text(planText(2, (json) => json['formatVersion'] = 2)),
      ),
      (
        'malformed UTF-8',
        () async =>
            ResponseBody.fromBytes([...utf8.encode(planText(2)), 0xC3], 200),
      ),
      (
        'a body that breaks off',
        () async => ResponseBody(
          Stream.multi(
            (body) => body
              ..add(utf8.encode(planText(2)))
              ..addError(const HttpException('closed'))
              ..closeSync(),
          ),
          200,
        ),
      ),
      ('the same revision', () => text(planText(1, _rename))),
      ('an older revision', () => text(planText(0, _rename))),
    ]) {
      test('$name leaves revision 1 in use and throws nothing', () async {
        final repository = await loaded();
        network.answer = answer;
        await repository.refresh();
        await pumpEventQueue();
        expect(network.requests, hasLength(1));
        expect(shown.single, FakePlanRepository.bundled);
        expect(errors, isEmpty);
        expect(cache.writes, isEmpty);

        // It is forgotten, and does not stand in the way of the next try.
        network.serve(planText(2));
        await repository.refresh();
        await pumpEventQueue();
        expect(revisions(), [1, 2]);
      });
    }

    test('a plan older than the cached one is not used', () async {
      cache.saved = planText(3);
      final repository = await loaded();
      network.serve(planText(2));
      await repository.refresh();
      await pumpEventQueue();
      expect(revisions(), [3]);
      expect(cache.writes, isEmpty);
    });

    test('the plan is kept before it is shown', () async {
      final writing = Completer<void>();
      cache.onWrite = () => writing.future;
      final repository = await loaded();
      network.serve(planText(2));
      final refreshing = repository.refresh();
      await pumpEventQueue();
      expect(cache.writes, [planText(2)]);
      expect(revisions(), [1]);
      writing.complete();
      await refreshing;
      await pumpEventQueue();
      expect(revisions(), [1, 2]);
    });

    test('a plan that cannot be kept is shown until the app closes', () async {
      cache.onWrite = () async => throw _full;
      final repository = await loaded();
      network.serve(planText(2));
      await repository.refresh();
      await pumpEventQueue();
      expect(revisions(), [1, 2]);
      expect(errors, isEmpty);

      await loaded();
      expect(revisions(), [1]);
    });

    test('a plan after one that could not be kept is kept', () async {
      cache.onWrite = () async => throw _full;
      final repository = await loaded();
      network.serve(planText(2));
      await repository.refresh();
      cache.onWrite = () async {};
      network.serve(planText(3));
      await repository.refresh();
      expect(cache.saved, planText(3));
    });

    test('an error while keeping it is no different', () async {
      cache.onWrite = () => throw StateError('broken');
      final repository = await loaded();
      network.serve(planText(2));
      await repository.refresh();
      await pumpEventQueue();
      expect(revisions(), [1, 2]);
      expect(errors, isEmpty);
    });

    test('an error while downloading is forgotten', () async {
      final repository = await loaded();
      // Dio would turn an error of its own into an exception.
      network.onCreate = () => throw StateError('broken');
      await repository.refresh();
      await pumpEventQueue();
      expect(revisions(), [1]);
      expect(errors, isEmpty);
    });

    test('keeping a plan holds it back for two seconds at most, and stops no '
        'later refresh', () {
      fakeAsync((async) {
        cache.onWrite = () => Completer<void>().future;
        final repository = start();
        unawaited(repository.load());
        async.flushMicrotasks();
        network.serve(planText(2));
        unawaited(repository.refresh());
        async.elapse(const Duration(milliseconds: 1999));
        expect(revisions(), [1]);
        async.elapse(const Duration(milliseconds: 1));
        expect(revisions(), [1, 2]);

        network.serve(planText(3));
        unawaited(repository.refresh());
        async.elapse(const Duration(seconds: 2));
        expect(revisions(), [1, 2, 3]);
      });
    });

    test('a slow write never replaces a newer plan', () {
      fakeAsync((async) {
        final slow = Completer<void>();
        cache.onWrite = () => slow.future;
        final repository = start();
        unawaited(repository.load());
        async.flushMicrotasks();
        for (final revision in [2, 3]) {
          network.serve(planText(revision));
          unawaited(repository.refresh());
          async.elapse(const Duration(seconds: 2));
          cache.onWrite = () async {};
        }
        expect(revisions(), [1, 2, 3]);
        slow.complete();
        async.flushMicrotasks();
        expect(cache.saved, planText(3));
      });
    });

    test('two at once are one', () async {
      final answer = Completer<ResponseBody>();
      network.answer = () => answer.future;
      final repository = await loaded();
      final first = repository.refresh();
      await repository.refresh();
      answer.complete(await text(planText(2)));
      await first;
      await pumpEventQueue();
      expect(network.requests, hasLength(1));
      expect(revisions(), [1, 2]);

      network.serve(planText(3));
      await repository.refresh();
      await pumpEventQueue();
      expect(revisions(), [1, 2, 3]);
    });

    test('nothing is asked for before a plan is loaded', () async {
      network.serve(planText(2));
      final repository = start();
      final loading = repository.load();
      await repository.refresh();
      expect(network.made, 0);
      await loading;
      await pumpEventQueue();
      expect(revisions(), [1]);
    });

    test('or after loading has failed', () async {
      network.serve(planText(2));
      final repository = start(bundle: 'not a plan');
      await expectLater(repository.load(), throwsStateError);
      await repository.refresh();
      await pumpEventQueue();
      expect(network.made, 0);
      expect(shown, isEmpty);
    });
  });
}

void _rename(Map<String, dynamic> json) =>
    objects(json, 'days').first['title'] = 'Renamed';

class _MemoryCache implements PlanFileCache {
  String? saved;
  final List<String> writes = [];
  Future<String?> Function()? onRead;
  Future<void> Function() onWrite = () async {};

  @override
  Future<String?> read() async => onRead == null ? saved : await onRead!();

  @override
  Future<void> write(String json) async {
    writes.add(json);
    await onWrite();
    saved = json;
  }
}

class _BrokenBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) => throw StateError('broken');

  @override
  Future<String> loadString(String key, {bool cache = true}) =>
      throw StateError('broken');
}

class _TextBundle extends CachingAssetBundle {
  new(this._text);

  final String _text;

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(utf8.encode(_text));

  @override
  Future<String> loadString(String key, {bool cache = true}) async => _text;
}
