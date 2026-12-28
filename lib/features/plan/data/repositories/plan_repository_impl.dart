import 'dart:async';

import 'package:diya/core/result/result.dart';
import 'package:diya/features/plan/data/datasources/plan_asset_source.dart';
import 'package:diya/features/plan/data/plan_parser.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';

class PlanRepositoryImpl implements PlanRepository {
  new(this._asset);

  final PlanAssetSource _asset;
  final _changes = StreamController<Plan>.broadcast();
  Plan? _current;

  @override
  Stream<Plan> watch() => Stream.multi((listener) {
    // A broadcast stream forgets what it sent, so a late listener is handed
    // the current plan here.
    if (_current case final plan?) listener.add(plan);
    final changes = _changes.stream.listen(listener.add);
    listener.onCancel = changes.cancel;
  });

  @override
  Future<void> load() async {
    switch (parsePlan(await _asset.read())) {
      case Ok(value: final plan):
        _current = plan;
        _changes.add(plan);
      case Err(:final message):
        throw StateError('The bundled plan is broken. $message');
    }
  }

  @override
  Future<void> refresh() async {}
}
