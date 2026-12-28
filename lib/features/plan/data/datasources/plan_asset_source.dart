import 'package:flutter/services.dart';

/// The plan that ships inside the app.
class PlanAssetSource {
  const new(this._bundle);

  static const _path = 'assets/plan/plan.json';

  final AssetBundle _bundle;

  // The bundle would remember a failed load, and fail again on every retry.
  Future<String> read() => _bundle.loadString(_path, cache: false);
}
