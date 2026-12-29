import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/usecases/reopen_day.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/presentation/cubits/day_cubit.dart';
import 'package:diya/features/plan/presentation/pages/verse_page.dart';
import 'package:diya/shared/widgets/verse_view.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/fake_repositories.dart';
import '../../../helpers/fonts.dart';
import '../../../helpers/plan_days.dart';
import '../../../helpers/reading.dart';
import '../../../helpers/screen.dart';

const _unreadable =
    'Your progress could not be read. Nothing has been changed.';

void main() {
  late FakePlanRepository plan;
  late FakeJourneyRepository journey;
  late int backs;

  setUpAll(loadFonts);
  setUp(() {
    plan = FakePlanRepository()..deliver();
    journey = FakeJourneyRepository()..deliver(begun(firstDay: 8));
    backs = 0;
  });

  Future<void> open(
    WidgetTester tester, {
    int day = 8,
    JourneyProgress? progress,
  }) async {
    if (progress != null) journey.deliver(progress);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.of(Prahar.todi),
        home: BlocProvider(
          create: (_) => DayCubit(plan, journey, ReopenDay(journey), day),
          child: VersePage(onBack: () => backs++),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Verse shown(WidgetTester tester) =>
      tester.widget<VerseView>(find.byType(VerseView)).verse;

  testWidgets('shows the verse of its own day, and Back below it', (
    tester,
  ) async {
    await open(tester, day: 4);
    expect(shown(tester), planDay(4).verse);
    expect(
      tester.getTopLeft(find.text('Back')).dy,
      greaterThan(tester.getBottomLeft(find.byType(VerseView)).dy),
    );
    await tester.tap(find.text('Back'));
    expect(backs, 1);
  });

  testWidgets('Urdu reads right to left, Hindi left to right', (tester) async {
    TextDirection direction(String text) =>
        tester.renderObject<RenderParagraph>(find.text(text)).textDirection;

    await open(tester);
    final verse = planDay(8).verse;
    for (final line in verse.urdu) {
      expect(direction(line), TextDirection.rtl);
      expect(tester.getTopRight(find.text(line)).dx, 800 - (800 - 480) / 2);
    }
    for (final line in verse.hindi) {
      expect(direction(line), TextDirection.ltr);
    }

    await open(tester, day: 4);
    expect(planDay(4).verse.urdu, isEmpty);
    for (final line in planDay(4).verse.hindi) {
      expect(direction(line), TextDirection.ltr);
    }
    expect(
      tester
          .renderObjectList<RenderParagraph>(find.byType(RichText))
          .every((text) => text.textDirection == TextDirection.ltr),
      isTrue,
    );
  });

  testWidgets('a closed day shows the verse it was closed with', (
    tester,
  ) async {
    final copy = PlanDay(
      number: 8,
      title: 'As it was',
      subtitle: '',
      isMilestone: false,
      reading: const [],
      practice: const [],
      make: '',
      questions: const [],
      targets: planDay(8).targets,
      verse: planDay(5).verse,
    );
    await open(
      tester,
      progress: begun(firstDay: 8, logs: {8: closedLog(8, on: 1, copy: copy)}),
    );
    expect(shown(tester), copy.verse);
    journey.deliver(begun(firstDay: 8));
    await tester.pumpAndSettle();
    expect(shown(tester), planDay(8).verse);
  });

  testWidgets('is centred when short, and scrolls from 44 when long', (
    tester,
  ) async {
    setScreen(tester, const Size(360, 1000));
    await open(tester);
    final top = tester.getTopLeft(find.byType(VerseView)).dy;
    final bottom = 1000 - tester.getBottomLeft(find.text('Back')).dy;
    expect(top, greaterThan(100));
    expect(top - bottom, closeTo(0, 40));

    setScreen(tester, const Size(360, 400));
    await open(tester);
    expect(tester.getTopLeft(find.byType(VerseView)).dy, 44);
    // The room above is inside what scrolls, so rising letters are not cut.
    final view = tester.getRect(find.byType(SingleChildScrollView));
    expect(view.top, 0);
    await tester.drag(find.byType(VerseView), const Offset(0, -900));
    await tester.pump();
    expect(tester.getBottomLeft(find.text('Back')).dy, lessThan(400));
  });

  testWidgets('progress that cannot be read can be tried again', (
    tester,
  ) async {
    journey.fail();
    await open(tester);
    expect(find.text(_unreadable), findsOneWidget);
    journey.deliverToNext(begun(firstDay: 8));
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.byType(VerseView), findsOneWidget);
  });

  testWidgets('every verse fits every screen', (tester) async {
    for (final (size, scale) in screens) {
      setScreen(tester, size, textScale: scale);
      for (var day = 1; day <= 23; day++) {
        await open(tester, day: day);
        await expectReadable(
          tester,
          size,
          reason: 'day $day at $size, $scale times',
        );
      }
    }
  });

  testWidgets('is at most 480 wide and centred', (tester) async {
    setScreen(tester, const Size(1200, 800));
    await open(tester);
    final verse = tester.getRect(find.byType(VerseView));
    expect(verse.width, lessThanOrEqualTo(480));
    expect(verse.center.dx, 600);
  });
}
