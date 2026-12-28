import 'dart:convert';

import 'package:diya/features/plan/data/datasources/plan_asset_source.dart';
import 'package:diya/features/plan/data/repositories/plan_repository_impl.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/plan_json.dart';

void main() {
  PlanRepositoryImpl repositoryWith(String file) =>
      PlanRepositoryImpl(PlanAssetSource(_FileBundle(file)));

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
    final repository = PlanRepositoryImpl(PlanAssetSource(file));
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

  test('refresh changes nothing yet', () async {
    final repository = repositoryWith(jsonEncode(planJson()));
    await repository.load();
    final before = await repository.watch().first;

    await repository.refresh();

    expect(await repository.watch().first, before);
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
