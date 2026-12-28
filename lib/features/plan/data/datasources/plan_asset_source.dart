import 'package:flutter/services.dart';

/// The plan that ships inside the app.
class PlanAssetSource {
  const new(this._bundle);

  static const _path = 'assets/plan/plan.json';

  final AssetBundle _bundle;

  Future<String> read() => _bundle.loadString(_path);
}
