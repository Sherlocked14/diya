import 'package:diya/features/journey/presentation/widgets/slow_clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/lifecycle.dart';
import '../../../helpers/pump_diya.dart';

void main() {
  late ValueListenable<double> seconds;

  Future<void> pump(
    WidgetTester tester, {
    bool reduceMotion = false,
    bool isShown = true,
  }) => pumpDiya(
    tester,
    TickerMode(
      enabled: isShown,
      child: SlowClock(
        builder: (context, now) {
          seconds = now;
          return const SizedBox(height: 10);
        },
      ),
    ),
    reduceMotion: reduceMotion,
  );

  /// How often it tells a new time in the next second.
  Future<int> beats(WidgetTester tester) async {
    var count = 0;
    void add() => count++;
    seconds.addListener(add);
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(microseconds: 8333));
    }
    seconds.removeListener(add);
    return count;
  }

  testWidgets('counts the seconds, 30 times in each', (tester) async {
    await pump(tester);
    expect(await beats(tester), inInclusiveRange(29, 31));
    expect(seconds.value, closeTo(1, 0.05));
    expect(isMoving(tester), isFalse, reason: 'no ticker at full speed');
  });

  testWidgets('stands at its beginning with reduced motion', (tester) async {
    await pump(tester);
    await beats(tester);
    await pump(tester, reduceMotion: true);
    expect(await beats(tester), 0);
    expect(seconds.value, 0);
  });

  testWidgets('rests while it is covered, and goes on from there', (
    tester,
  ) async {
    await pump(tester);
    await beats(tester);
    final before = seconds.value;
    await pump(tester, isShown: false);
    expect(await beats(tester), 0);
    await pump(tester);
    expect(seconds.value, before);
    expect(await beats(tester), greaterThan(28));
  });

  testWidgets('rests while the app is out of sight', (tester) async {
    await pump(tester);
    [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    expect(await beats(tester), 0);
    leaveAndComeBack(tester);
    expect(await beats(tester), greaterThan(28));
  });
}
