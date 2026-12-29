import 'dart:async';

import 'package:diya/core/result/result.dart';
import 'package:diya/features/plan/data/datasources/plan_asset_source.dart';
import 'package:diya/features/plan/data/datasources/plan_file_cache.dart';
import 'package:diya/features/plan/data/datasources/plan_remote_source.dart';
import 'package:diya/features/plan/data/plan_parser.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';

class PlanRepositoryImpl implements PlanRepository {
  new(this._asset, this._cache, this._remote);

  /// How long the cache may take to read or write a plan.
  static const _maxCacheWait = Duration(seconds: 2);

  final PlanAssetSource _asset;
  final PlanFileCache _cache;
  final PlanRemoteSource _remote;
  final _changes = StreamController<Plan>.broadcast();
  Plan? _current;
  bool _isRefreshing = false;

  /// Ends when every write so far has ended.
  Future<void> _written = Future.value();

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
    final cached = await _readCache();
    try {
      final bundled = await _readBundle();
      final isCacheNewer = cached != null && cached.revision > bundled.revision;
      _use(isCacheNewer ? cached : bundled);
    } on Object {
      if (cached == null) rethrow;
      _use(cached);
    }
  }

  @override
  Future<void> refresh() async {
    final current = _current;
    if (current == null || _isRefreshing) return;
    _isRefreshing = true;
    try {
      final text = await _remote.fetch();
      if (parsePlan(text) case Ok(value: final plan)
          when plan.revision > current.revision) {
        await _keep(text);
        _use(plan);
      }
    } on Object {
      // The owner can do nothing about it, and the plan in use is still good.
    } finally {
      _isRefreshing = false;
    }
  }

  void _use(Plan plan) => _changes.add(_current = plan);

  Future<Plan> _readBundle() async => switch (parsePlan(await _asset.read())) {
    Ok(value: final plan) => plan,
    Err(:final message) => throw StateError(
      'The bundled plan is broken. $message',
    ),
  };

  /// Null if no good plan can be read in time. The bundled one is always there.
  Future<Plan?> _readCache() async {
    try {
      final text = await _cache.read().timeout(_maxCacheWait);
      if (text == null) return null;
      return switch (parsePlan(text)) {
        Ok(value: final plan) => plan,
        Err() => null,
      };
    } on Object {
      return null;
    }
  }

  /// Writes take turns, so that a slow one never replaces a newer plan.
  Future<void> _keep(String text) async {
    final write = _written.then((_) => _cache.write(text));
    _written = write.then((_) {}, onError: (_) {});
    try {
      await write.timeout(_maxCacheWait);
    } on Object {
      // The plan is still good until the app closes, and is downloaded again
      // after that.
    }
  }
}
