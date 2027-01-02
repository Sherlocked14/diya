import 'package:clock/clock.dart';
import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/presentation/cubits/pond_cubit.dart';
import 'package:diya/features/journey/presentation/widgets/pond_flower.dart';
import 'package:diya/features/journey/presentation/widgets/pond_strip.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/fake_repositories.dart';
import '../../../helpers/fake_sitting_repository.dart';
import '../../../helpers/fonts.dart';
import '../../../helpers/reading.dart';
import '../../../helpers/screen.dart';

void main() {
  final ten = DateTime(2027, 1, 1, 10);
  DateTime after(int minutes) => ten.add(Duration(minutes: minutes));

  late FakeSittingRepository sittings;
  late int opened;

  setUpAll(loadFonts);

  setUp(() {
    sittings = FakeSittingRepository();
    opened = 0;
  });

  Future<void> open(WidgetTester tester, [List<Sitting>? all]) =>
      withClock(Clock.fixed(after(1000)), () async {
        if (all != null) sittings.deliver(all);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider(create: (_) => MomentCubit()),
              BlocProvider(
                create: (_) => PondCubit(
                  FakePlanRepository()..deliver(),
                  FakeJourneyRepository()..deliver(begun(firstDay: 8)),
                  sittings,
                ),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.of(Prahar.yaman),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: PondStrip(onOpen: () => opened++),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      });

  List<double> shown(WidgetTester tester) => [
    for (final flower in tester.widgetList<PondFlower>(find.byType(PondFlower)))
      flower.openness,
  ];

  testWidgets('shows the latest five, the newest last, and the sum of all', (
    tester,
  ) async {
    await open(tester, [
      for (var i = 1; i <= 6; i++) sittingAt(after(i * 50), stopped: i * 5),
      sittingAt(after(400), day: 9, targetId: 'd09-build'),
    ]);
    expect(shown(tester), [
      for (final m in [15, 20, 25, 30, 45]) m / 45,
    ]);
    expect(find.text('7 lotuses, 2 h 30 min'), findsOneWidget);
  });

  testWidgets('one is enough', (tester) async {
    await open(tester, [sittingAt(ten)]);
    expect(shown(tester), [1]);
    expect(find.text('1 lotus, 45 min'), findsOneWidget);
  });

  testWidgets('takes no room while there is nothing to show', (tester) async {
    await open(tester, []);
    expect(tester.getSize(find.byType(PondStrip)).height, 0);
    await open(tester);
    expect(tester.getSize(find.byType(PondStrip)).height, 0);
    sittings.fail();
    await open(tester);
    expect(tester.getSize(find.byType(PondStrip)).height, 0);
  });

  testWidgets('opens the pond, wherever it is tapped', (tester) async {
    await open(tester, [sittingAt(ten)]);
    await tester.tap(find.byType(PondFlower));
    await tester.tap(find.text('1 lotus, 45 min'));
    expect(opened, 2);
  });

  testWidgets('never moves', (tester) async {
    await open(tester, [sittingAt(ten)]);
    final seconds = tester.widget<PondFlower>(find.byType(PondFlower)).seconds;
    await tester.pump(const Duration(seconds: 2));
    expect(seconds.value, 0);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('is one button for a screen reader', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester, [for (var i = 0; i < 4; i++) sittingAt(after(i * 50))]);
    const words = 'Your pond, 4 lotuses, 180 minutes';
    expect(
      tester.getSemantics(find.bySemanticsLabel(words)),
      matchesSemantics(
        label: words,
        isButton: true,
        isEnabled: true,
        hasEnabledState: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('fits every screen and text size', (tester) async {
    for (final (size, scale) in screens) {
      setScreen(tester, size, textScale: scale);
      await open(tester, [
        for (var i = 0; i < 9; i++) sittingAt(after(i * 100), minutes: 90),
      ]);
      await expectReadable(tester, size, reason: '$size at $scale');
      final strip = Offset.zero & size;
      for (final flower in find.byType(PondFlower).evaluate()) {
        final place = tester.getRect(find.byWidget(flower.widget));
        expect(strip.expandToInclude(place), strip, reason: '$size');
      }
    }
  });
}
