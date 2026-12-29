import 'dart:async';
import 'dart:ui' show BoxHeightStyle, Tristate;

import 'package:clock/clock.dart';
import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/domain/usecases/start_journey.dart';
import 'package:diya/features/journey/presentation/cubits/start_cubit.dart';
import 'package:diya/features/journey/presentation/pages/start_page.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/fake_repositories.dart';
import '../../../helpers/fonts.dart';
import '../../../helpers/haptics.dart';
import '../../../helpers/screen.dart';

final Finder _heading = find.textContaining('Which day');
const _failure = 'That could not be saved. Try again.';

void main() {
  late FakeJourneyRepository journey;

  setUpAll(loadFonts);
  setUp(() => journey = FakeJourneyRepository());

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(Prahar.bhairav),
        home: BlocProvider(
          create: (_) => StartCubit(
            FakePlanRepository()..deliver(),
            StartJourney(journey),
          ),
          child: const StartPage(),
        ),
      ),
    );
    await tester.pump();
  }

  Finder button(String label) => find.bySemanticsLabel(label);

  bool isEnabled(WidgetTester tester, String label) =>
      tester.getSemantics(button(label)).flagsCollection.isEnabled ==
      Tristate.isTrue;

  Future<void> press(WidgetTester tester, String label, {int times = 1}) async {
    for (var i = 0; i < times; i++) {
      await tester.ensureVisible(button(label));
      await tester.tap(button(label));
      await tester.pump();
    }
  }

  testWidgets('choosing Day 4 starts the journey on Day 4', (tester) async {
    var now = DateTime(2027, 1, 4, 23);
    await withClock(Clock(() => now), () async {
      await open(tester);
      await press(tester, 'Later day', times: 3);
      now = DateTime(2027, 1, 5, 9);
      await press(tester, 'Begin');
    });
    expect(journey.starts, [(firstDay: 4, on: const AppDate(2027, 1, 5))]);
  });

  testWidgets('it begins at Day 1 with the title and subtitle of the day', (
    tester,
  ) async {
    await open(tester);
    final [first, second, ...] = FakePlanRepository.bundled.days;
    expect(_heading, findsOneWidget);
    expect(find.text('Earlier days are marked as finished.'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('${first.title}. ${first.subtitle}.'), findsOneWidget);

    await press(tester, 'Later day');
    expect(find.text('2'), findsOneWidget);
    expect(find.text('${second.title}. ${second.subtitle}.'), findsOneWidget);
  });

  testWidgets('the days stop at 1 and 23', (tester) async {
    await open(tester);
    expect(isEnabled(tester, 'Earlier day'), isFalse);
    expect(isEnabled(tester, 'Later day'), isTrue);

    await press(tester, 'Later day', times: 25);
    expect(find.text('23'), findsOneWidget);
    expect(isEnabled(tester, 'Later day'), isFalse);

    await press(tester, 'Earlier day');
    expect(find.text('22'), findsOneWidget);
    expect(isEnabled(tester, 'Later day'), isTrue);
  });

  testWidgets('the number is announced when it changes', (tester) async {
    await open(tester);
    await press(tester, 'Later day');
    expect(
      tester.getSemantics(find.text('2')),
      isSemantics(label: 'Day 2', isLiveRegion: true),
    );
  });

  testWidgets('beginning feels finished once it is saved', (tester) async {
    final felt = recordHaptics(tester);
    final saving = Completer<void>();
    journey.onStart = () => saving.future;
    await open(tester);
    await press(tester, 'Later day');
    expect(felt, [tick]);
    await press(tester, 'Begin');
    expect(felt, [tick]);
    saving.complete();
    await tester.pump();
    expect(felt, [tick, finished]);
  });

  testWidgets('each failure to begin is felt', (tester) async {
    final felt = recordHaptics(tester);
    journey.onStart = () async => throw Exception('disk full');
    await open(tester);
    await press(tester, 'Begin');
    await tester.pump();
    await press(tester, 'Begin');
    await tester.pump();
    expect(felt, [refused, refused]);
  });

  testWidgets('a double tap starts once', (tester) async {
    final saving = Completer<void>();
    journey.onStart = () => saving.future;
    await open(tester);
    await tester.tap(find.text('Begin'));
    await tester.tap(find.text('Begin'));
    await tester.pump();
    expect(isEnabled(tester, 'Begin'), isFalse);
    expect(isEnabled(tester, 'Later day'), isFalse);
    await tester.tap(find.text('Begin'));
    saving.complete();
    await tester.pump();
    expect(journey.starts, hasLength(1));
    expect(isEnabled(tester, 'Begin'), isFalse);
  });

  testWidgets('a failed save keeps the day and can be tried again', (
    tester,
  ) async {
    journey.onStart = () async => throw Exception('disk full');
    await open(tester);
    await press(tester, 'Later day', times: 3);
    expect(find.text(_failure), findsNothing);
    await press(tester, 'Begin');
    await tester.pump();

    expect(find.text('4'), findsOneWidget);
    expect(
      tester.getSemantics(find.text(_failure)),
      isSemantics(label: _failure, isLiveRegion: true),
    );

    journey.onStart = () async {};
    await press(tester, 'Begin');
    expect(find.text(_failure), findsNothing);
    expect(journey.starts, hasLength(2));
    expect(journey.starts.last.firstDay, 4);
  });

  group('a save that never finishes', () {
    late Completer<void> first;

    Future<void> beginOnDay4(WidgetTester tester) async {
      first = Completer<void>();
      journey.onStart = () => first.future;
      await open(tester);
      await press(tester, 'Later day', times: 3);
      await press(tester, 'Begin');
    }

    testWidgets('can be tried again after 10 seconds', (tester) async {
      await beginOnDay4(tester);
      await tester.pump(const Duration(milliseconds: 9900));
      expect(isEnabled(tester, 'Begin'), isFalse);
      expect(find.text(_failure), findsNothing);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      expect(isEnabled(tester, 'Begin'), isTrue);
      expect(find.text(_failure), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
    });

    testWidgets('does not disturb the next try when it fails late', (
      tester,
    ) async {
      await beginOnDay4(tester);
      await tester.pump(const Duration(seconds: 10));
      await tester.pump();
      journey.onStart = () => Completer<void>().future;
      await press(tester, 'Begin');
      expect(isEnabled(tester, 'Begin'), isFalse);

      first.completeError(Exception('disk full'));
      await tester.pump();
      await tester.pump();
      expect(isEnabled(tester, 'Begin'), isFalse);
      expect(find.text(_failure), findsNothing);
      await tester.pump(const Duration(seconds: 10));
    });
  });

  testWidgets('leaving while it saves is harmless', (tester) async {
    final saving = Completer<void>();
    journey.onStart = () => saving.future;
    await open(tester);
    await press(tester, 'Begin');
    await tester.pumpWidget(const SizedBox());
    saving.completeError(Exception('disk full'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  for (final (size, scale) in [
    (const Size(320, 480), 1.0),
    (const Size(320, 480), 2.0),
    (const Size(360, 640), 1.3),
  ]) {
    testWidgets('everything can be reached at $size and $scale times text', (
      tester,
    ) async {
      setScreen(tester, size, textScale: scale);
      journey.onStart = () async => throw Exception('disk full');
      await open(tester);
      await press(tester, 'Later day', times: 22);
      await press(tester, 'Begin');
      await tester.pump();
      await tester.ensureVisible(find.text(_failure));
      await tester.pump();
      expect(tester.takeException(), isNull);
      final message = tester.getRect(find.text(_failure));
      expect(message.bottom, lessThanOrEqualTo(size.height));
      for (final label in ['Earlier day', 'Later day']) {
        final target = tester.getSemantics(button(label)).rect.size;
        expect(target.shortestSide, greaterThanOrEqualTo(48));
      }
    });
  }

  /// The lines the heading is drawn in.
  List<String> headingLines(WidgetTester tester) {
    final paragraph = tester.renderObject<RenderParagraph>(_heading);
    final text = paragraph.text.toPlainText();
    final lines = <double, String>{};
    for (var i = 0; i < text.length; i++) {
      final box = paragraph
          .getBoxesForSelection(
            TextSelection(baseOffset: i, extentOffset: i + 1),
            boxHeightStyle: BoxHeightStyle.max,
          )
          .first;
      if (text[i] != ' ') {
        expect(box.right, lessThanOrEqualTo(paragraph.constraints.maxWidth));
      }
      final character = text[i] == '\u00A0' ? ' ' : text[i];
      lines.update(box.top, (l) => l + character, ifAbsent: () => character);
    }
    return [for (final line in lines.values) line.trim()];
  }

  for (final width in [320.0, 360.0, 380.0, 411.0]) {
    testWidgets('the heading breaks well, $width wide', (tester) async {
      setScreen(tester, Size(width, 800));
      await open(tester);
      expect(headingLines(tester), ['Which day', 'are you on?']);

      setScreen(tester, Size(width, 800), textScale: 1.3);
      await tester.pump();
      expect(headingLines(tester), ['Which day', 'are you on?']);

      setScreen(tester, Size(width, 800), textScale: 2);
      await tester.pump();
      expect(tester.takeException(), isNull);
      // Too large to keep three words together, but no word is cut.
      expect(headingLines(tester).join(' ').split(' '), [
        'Which',
        'day',
        'are',
        'you',
        'on?',
      ]);
    });
  }

  testWidgets('it stays clear of the system bars', (tester) async {
    setScreen(tester, const Size(320, 480), textScale: 2);
    tester.view.padding = const FakeViewPadding(top: 40, bottom: 48);
    await open(tester);
    expect(tester.getRect(_heading).top, greaterThanOrEqualTo(40));
  });
}
