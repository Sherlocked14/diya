import 'package:diya/core/screen/screen_awake.dart';

/// Remembers what the phone's screen was asked to do.
class FakeScreenAwake implements ScreenAwake {
  final List<bool> asked = [];

  @override
  void keep({required bool on}) => asked.add(on);
}
