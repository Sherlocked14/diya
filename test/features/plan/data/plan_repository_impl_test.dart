import 'dart:convert';
import 'dart:io';

import 'package:diya/features/plan/data/datasources/plan_asset_source.dart';
import 'package:diya/features/plan/data/datasources/plan_file_cache.dart';
import 'package:diya/features/plan/data/datasources/plan_remote_source.dart';
import 'package:diya/features/plan/data/repositories/plan_repository_impl.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_network.dart';
import '../../../helpers/plan_json.dart';

void main() {
  PlanRepositoryImpl repositoryOf(_FileBundle file) => PlanRepositoryImpl(
    PlanAssetSource(file),
    PlanFileCache(() => throw const FileSystemException('no folder')),
    PlanRemoteSource(FakeNetwork().createDio),
  );
  PlanRepositoryImpl repositoryWith(String file) =>
      repositoryOf(_FileBundle(file));

  test('listeners from before and after load() both get the plan', () async {
    final repository = repositoryWith(jsonEncode(planJson()));
    final early = repository.watch().first;

    await repository.load();
    final late = repository.watch().first;

    expect((await early).days, hasLength(23));
    expect(await late, await early);
  });

  test('a listener gets the current plan, then later ones', () async {
    final file = _FileBundle(jsonEncode(planJson()));
    final repository = repositoryOf(file);
    await repository.load();
    final revisions = <int>[];
    final subscription = repository.watch().listen(
      (plan) => revisions.add(plan.revision),
    );
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    file.content = jsonEncode(planJson()..['revision'] = 2);
    await repository.load();
    await pumpEventQueue();

    expect(revisions, [1, 2]);
  });

  for (final (name, file) in [
    ('breaks a rule', jsonEncode(planJson()..['formatVersion'] = 2)),
    ('lacks a field', jsonEncode(planJson()..remove('revision'))),
    ('is not JSON', 'not a plan'),
  ]) {
    test('a bundled plan that $name is a bug', () {
      expect(repositoryWith(file).load(), throwsStateError);
    });
  }
}

class _FileBundle extends CachingAssetBundle {
  new(this.content);

  String content;

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(utf8.encode(content));

  @override
  Future<String> loadString(String key, {bool cache = true}) async => content;
}
