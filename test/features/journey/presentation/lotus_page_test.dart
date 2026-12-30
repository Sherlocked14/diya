import 'package:clock/clock.dart';
import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/presentation/cubits/lotus_cubit.dart';
import 'package:diya/features/journey/presentation/pages/lotus_page.dart';
import 'package:diya/features/journey/presentation/widgets/lotus_scene.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:diya/shared/widgets/diya_link.dart';
import 'package:diya/shared/widgets/diya_option.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/contrast.dart';
import '../../../helpers/fake_bell.dart';
import '../../../helpers/fake_repositories.dart';
import '../../../helpers/fake_screen_awake.dart';
import '../../../helpers/fake_sitting_repository.dart';
import '../../../helpers/fonts.dart';
import '../../../helpers/haptics.dart';
import '../../../helpers/plan_days.dart';
import '../../../helpers/reading.dart';
import '../../../helpers/screen.dart';

const _build = 'Build SyncKit';
const _failure = 'That could not be saved. Try again.';

void main() {
  final day8 = planDay(8);
  final ten = DateTime(2027, 1, 1, 10);
  final items = {for (final item in day8.reading) item.id};

  late FakePlanRepository plan;
  late FakeJourneyRepository journey;
  late FakeSittingRepository sittings;
  late FakeScreenAwake screen;
  late FakeBell bell;
  late DateTime now;
  late int backs;

  setUpAll(loadFonts);
  setUp(() {
    plan = FakePlanRepository()..deliver();
    journey = FakeJourneyRepository()..deliver(begun(firstDay: 8));
    sittings = FakeSittingRepository()..deliver([]);
    screen = FakeScreenAwake();
    bell = FakeBell();
    now = ten;
    backs = 0;
  });

  Future<T> atNow<T>(Future<T> Function() run) =>
      withClock(Clock(() => now), run);

  /// Opens the page [after] minutes past ten, with [all] the sittings so far.
  Future<void> open(
    WidgetTester tester, {
    List<Sitting>? all,
    int after = 0,
    Prahar prahar = Prahar.todi,
    String targetId = 'd08-build',
  }) => atNow(() async {
    if (all != null) sittings.deliver(all);
    now = ten.add(Duration(minutes: after));
    await tester.pumpWidget(
      BlocProvider(
        key: UniqueKey(),
        create: (_) => MomentCubit(),
        child: MaterialApp(
          theme: AppTheme.of(prahar),
          home: BlocProvider(
            create: (_) =>
                LotusCubit(plan, journey, sittings, day: 8, targetId: targetId),
            child: LotusPage(screen: screen, bell: bell, onBack: () => backs++),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  });

  Future<void> deliver(WidgetTester tester, List<Sitting> all) =>
      atNow(() async {
        sittings.deliver(all);
        await tester.pump();
        await tester.pump();
      });

  Future<void> tap(WidgetTester tester, String label, {int times = 1}) =>
      atNow(() async {
        for (var i = 0; i < times; i++) {
          await tester.ensureVisible(find.text(label));
          await tester.tap(find.text(label));
          await tester.pump();
        }
        await tester.pump();
      });

  double openness(WidgetTester tester) => withClock(
    Clock(() => now),
    tester.widget<LotusScene>(find.byType(LotusScene)).openness,
  );

  List<String> words(WidgetTester tester) => [
    for (final text in tester.widgetList<Text>(find.byType(Text))) text.data!,
  ]..remove('Back');

  final everyState = <String, (List<Sitting>, int)>{
    'closed': ([], 0),
    'opening': ([sittingAt(ten)], 19),
    'resting': (
      [sittingAt(ten, stopped: 19), sittingAt(ten, targetId: 'd08-practise')],
      20,
    ),
    'open': ([sittingAt(ten)], 60),
  };

  group('the bell', () {
    const here = (day: 8, targetId: 'd08-build');

    testWidgets('is silent for the lotus on the screen', (tester) async {
      for (final (name, (all, after)) in everyState.entries.map(
        (e) => (e.key, e.value),
      )) {
        await open(tester, all: all, after: after);
        expect(
          bell.muted,
          name == 'opening' || name == 'open' ? here : null,
          reason: name,
        );
      }
    });

    testWidgets('may ring once the page is left or rests', (tester) async {
      await open(tester, all: [sittingAt(ten)], after: 19);
      expect(bell.muted, here);
      await deliver(tester, [sittingAt(ten, stopped: 19)]);
      expect(bell.muted, isNull);

      await open(tester, all: [sittingAt(ten)], after: 19);
      expect(bell.muted, here);
      await tester.pumpWidget(const SizedBox());
      expect(bell.muted, isNull);
    });

    testWidgets("another lake's silence is left alone", (tester) async {
      await open(tester, all: [sittingAt(ten)], after: 19);
      const other = (day: 8, targetId: 'd08-practise');
      bell.mute(other);
      await tester.pumpWidget(const SizedBox());
      expect(bell.muted, other);
    });

    testWidgets('is asked for once a sitting has begun', (tester) async {
      sittings.onSave = () async => throw StateError('full');
      await open(tester);
      await tap(tester, 'Begin');
      expect(bell.asks, 0);
      sittings.onSave = () async {};
      await tap(tester, 'Begin');
      expect(bell.asks, 1);

      await open(tester, all: [sittingAt(ten, stopped: 19)], after: 20);
      await tap(tester, 'Go on');
      expect(bell.asks, 1);
    });
  });

  group('what is shown', () {
    testWidgets('a bud, and how long to sit', (tester) async {
      await open(tester);
      expect(words(tester), [
        _build,
        'How long will you sit?',
        '15 min',
        '25 min',
        '45 min',
        '1 h',
        '1 h 30 min',
        'Begin',
      ]);
      expect(openness(tester), 0);
    });

    testWidgets('what is left while it opens', (tester) async {
      await open(tester, all: [sittingAt(ten)], after: 19);
      expect(words(tester), [_build, '26 minutes left', 'Pause']);
      await open(tester, all: [sittingAt(ten)], after: 44);
      expect(words(tester), [_build, '1 minute left', 'Pause']);
    });

    testWidgets('that it rests', (tester) async {
      await open(tester, all: [sittingAt(ten, stopped: 19)], after: 600);
      expect(words(tester), [
        _build,
        '26 minutes left, resting',
        'Go on',
        'Begin a new one',
      ]);
    });

    testWidgets('that it is open, and whether the lamp is lit', (tester) async {
      await open(tester, all: [sittingAt(ten)], after: 60);
      expect(words(tester), [
        'The lotus is open',
        '45 minutes with $_build',
        'Light the lamp',
        'Sit again',
      ]);
      journey.deliver(
        begun(
          firstDay: 8,
          lit: {
            8: {'d08-build'},
          },
        ),
      );
      await atNow(tester.pump);
      await atNow(tester.pump);
      expect(words(tester), [
        'The lotus is open',
        '45 minutes with $_build',
        'Sit again',
      ]);
    });

    testWidgets('which other lotus will rest', (tester) async {
      const opening = 'Another lotus is opening, with Practise the syntax. ';
      final other = sittingAt(ten, targetId: 'd08-practise');
      await open(tester, all: [other]);
      expect(find.text('${opening}It will rest when you begin.'), findsOne);
      await open(tester, all: [sittingAt(ten, stopped: 5), other], after: 6);
      expect(find.text('${opening}It will rest when you go on.'), findsOne);
      await open(tester, all: [sittingAt(ten, targetId: 'gone')]);
      expect(
        find.text('Another lotus is opening. It will rest when you begin.'),
        findsOne,
      );
    });

    testWidgets('the lotus follows the time kept', (tester) async {
      await open(tester, all: [sittingAt(ten)], after: 30);
      expect(openness(tester), closeTo(2 / 3, 1e-9));
      now = ten.add(const Duration(minutes: 36));
      expect(openness(tester), closeTo(0.8, 1e-9), reason: 'with no news');
      await open(tester, all: [sittingAt(ten, before: 30, stopped: 6)]);
      expect(openness(tester), closeTo(0.8, 1e-9));
      await open(tester, all: [sittingAt(ten)], after: 600);
      expect(openness(tester), 1);
    });

    testWidgets('the minutes go down by themselves', (tester) async {
      await open(tester, all: [sittingAt(ten)], after: 19);
      now = now.add(const Duration(minutes: 1));
      await atNow(() => tester.pump(const Duration(minutes: 1)));
      expect(find.text('25 minutes left'), findsOne);
    });
  });

  group('sitting', () {
    testWidgets('each step is saved and felt', (tester) async {
      final felt = recordHaptics(tester);
      await open(tester);
      await tap(tester, '25 min');
      expect(felt, [tick]);
      felt.clear();
      await tap(tester, 'Begin');
      await deliver(tester, [sittingAt(ten, minutes: 25)]);
      expect(find.text('25 minutes left'), findsOne);
      await tap(tester, 'Pause');
      await deliver(tester, [sittingAt(ten, minutes: 25, stopped: 5)]);
      await tap(tester, 'Go on');
      expect(sittings.saves, [
        (day: 8, target: 'd08-build', minutes: 25),
        'pause',
        (day: 8, wentOn: 'd08-build'),
      ]);
      expect(felt, [light, light, light]);
    });

    testWidgets('a double tap begins one', (tester) async {
      final felt = recordHaptics(tester);
      await open(tester);
      await tap(tester, 'Begin', times: 2);
      expect(sittings.saves, hasLength(1));
      expect(felt, [light]);
    });

    testWidgets('what cannot be saved is told and felt', (tester) async {
      final felt = recordHaptics(tester);
      sittings.onSave = () async => throw StateError('full');
      await open(tester);
      await tap(tester, 'Begin');
      expect(find.text(_failure), findsOne);
      expect(find.text('Begin'), findsOne);
      expect(openness(tester), 0);
      await tap(tester, 'Begin');
      expect(felt, [refused, refused]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an open lotus is felt once, and only when it opens here', (
      tester,
    ) async {
      final felt = recordHaptics(tester);
      await open(tester, all: [sittingAt(ten)], after: 60);
      expect(felt, isEmpty);

      await open(tester, all: [sittingAt(ten)], after: 44);
      now = now.add(const Duration(minutes: 1));
      await atNow(() => tester.pump(const Duration(minutes: 1)));
      await atNow(() => tester.pump(const Duration(minutes: 5)));
      expect(find.text('The lotus is open'), findsOne);
      expect(felt, [finished]);
    });

    testWidgets('an older open lotus is not celebrated again', (tester) async {
      final felt = recordHaptics(tester);
      final older = sittingAt(ten, minutes: 25);
      final newer = sittingAt(ten.add(const Duration(minutes: 60)));
      await open(tester, all: [older], after: 60);
      await tap(tester, 'Sit again');
      await tap(tester, 'Begin');
      await deliver(tester, [older, newer]);
      // Within its first minute, so the new one is thrown away.
      await tap(tester, 'Pause');
      await deliver(tester, [older]);
      expect(find.text('The lotus is open'), findsOne);
      expect(felt, [light, light]);
    });

    testWidgets('lighting feels as it does on Today', (tester) async {
      final felt = recordHaptics(tester);
      await open(tester, all: [sittingAt(ten)], after: 60);
      await tap(tester, 'Light the lamp');
      expect(journey.saves, [(day: 8, target: 'd08-build', lit: true)]);
      expect(felt, [light]);

      felt.clear();
      journey.deliver(
        begun(
          firstDay: 8,
          read: {8: items},
          lit: {
            8: {
              for (final PlanTarget(:id) in day8.targets)
                if (id != 'd08-build') id,
            },
          },
        ),
      );
      await open(tester, all: [sittingAt(ten)], after: 60);
      await tap(tester, 'Light the lamp');
      expect(felt, [finished]);
    });

    testWidgets('sit again offers a new bud', (tester) async {
      await open(tester, all: [sittingAt(ten, minutes: 25)], after: 60);
      await tap(tester, 'Sit again');
      expect(find.text('Begin'), findsOne);
      expect(openness(tester), 0);
      expect(sittings.saves, isEmpty);
    });
  });

  testWidgets('the screen stays on only while a lotus opens', (tester) async {
    await open(tester);
    expect(screen.asked, isEmpty);
    await deliver(tester, [sittingAt(ten)]);
    expect(screen.asked, [true]);
    await deliver(tester, [sittingAt(ten, stopped: 5)]);
    expect(screen.asked, [true, false]);
    await deliver(tester, [sittingAt(ten)]);
    now = ten.add(const Duration(minutes: 45));
    await atNow(() => tester.pump(const Duration(minutes: 45)));
    await atNow(tester.pump);
    expect(screen.asked, [true, false, true, false]);

    await open(tester, all: [sittingAt(ten)], after: 5);
    expect(screen.asked.last, isTrue);
    await tester.pumpWidget(const SizedBox());
    expect(screen.asked.last, isFalse);
  });

  group('a screen reader', () {
    SemanticsNode node(WidgetTester tester, String label) =>
        tester.getSemantics(find.text(label));

    testWidgets('hears the lamp, what is left and the buttons', (tester) async {
      await open(tester, all: [sittingAt(ten)], after: 19);
      expect(node(tester, _build).flagsCollection.isHeader, isTrue);
      final left = node(tester, '26 minutes left');
      expect(left.flagsCollection.isLiveRegion, isFalse);
      expect(node(tester, 'Pause').flagsCollection.isButton, isTrue);
    });

    testWidgets('is told once that the lotus is open', (tester) async {
      await open(tester, all: [sittingAt(ten)], after: 60);
      final title = node(tester, 'The lotus is open');
      expect(title.flagsCollection.isLiveRegion, isTrue);
      expect(title.flagsCollection.isHeader, isTrue);
    });

    testWidgets('comes to the way back first', (tester) async {
      await open(tester, all: [sittingAt(ten)], after: 19);
      final nodes = tester.semantics.simulatedAccessibilityTraversal();
      expect(nodes.map((node) => node.label), [
        'Back',
        _build,
        '26 minutes left',
        'Pause',
      ]);
    });

    testWidgets('hears which length is chosen', (tester) async {
      await open(tester);
      final chosen = [
        for (final option in tester.widgetList<DiyaOption>(
          find.byType(DiyaOption),
        ))
          if (option.isSelected) option.label,
      ];
      expect(chosen, ['45 min']);
    });
  });

  group('the page', () {
    for (final MapEntry(key: name, value: (all, after)) in everyState.entries) {
      testWidgets('cuts nothing off when $name', (tester) async {
        for (final (size, scale) in [...screens, (const Size(320, 480), 2.0)]) {
          final why = '$name, $size at $scale';
          setScreen(tester, size, textScale: scale);
          await open(tester, all: all, after: after);
          expect(
            tester.getSize(find.byType(LotusScene, skipOffstage: false)).height,
            greaterThanOrEqualTo(120),
            reason: why,
          );
          await expectReadable(tester, size, reason: why);
          // Large words on a short screen push it out of sight at first.
          await tester.ensureVisible(find.text('Back', skipOffstage: false));
          await tester.pump();
          expect(find.text('Back').hitTestable(), findsOne, reason: why);
          for (final button in find.byType(Pressable).evaluate()) {
            expect(button.size!.height, greaterThanOrEqualTo(48));
            expect(button.size!.width, greaterThanOrEqualTo(48));
          }
        }
      });
    }

    testWidgets('has its way back in sight on a phone on its side', (
      tester,
    ) async {
      // With larger text the page may have to scroll to it.
      for (final size in const [Size(640, 360), Size(800, 360)]) {
        setScreen(tester, size);
        tester.view.padding = const FakeViewPadding(top: 24);
        for (final MapEntry(:key, value: (all, after)) in everyState.entries) {
          await open(tester, all: all, after: after);
          final back = find.text('Back');
          expect(back.hitTestable(), findsOne, reason: '$key, $size');
          expect(
            tester.getTopLeft(back).dy,
            // The status bar ends at 24. Above the letters is some room.
            greaterThanOrEqualTo(20),
            reason: '$key, $size',
          );
        }
      }
    });

    testWidgets('gives the lotus all the room the words leave', (tester) async {
      setScreen(tester, const Size(360, 780));
      await open(tester, all: [sittingAt(ten)]);
      final scene = tester.getRect(find.byType(LotusScene));
      expect(scene.topLeft, Offset.zero);
      expect(scene.width, 360);
      expect(tester.getRect(find.byType(DiyaButton)).bottom, 780 - 24);
    });

    testWidgets('its way back and the status bar can be read over every '
        'sky', (tester) async {
      setScreen(tester, const Size(360, 780));
      for (final prahar in Prahar.values) {
        final colors = DiyaColors.of(prahar);
        await open(tester, prahar: prahar);
        await tester.pump();
        final back = tester.renderObject<RenderParagraph>(find.text('Back'));
        expect(back.text.style!.color, colors.ink);
        expect(
          contrast(colors.ink, colors.skyTop),
          greaterThanOrEqualTo(4.5),
          reason: '$prahar',
        );
        final icons = SystemChrome.latestStyle!.statusBarIconBrightness;
        expect(
          contrast(
            icons == Brightness.dark ? Colors.black : Colors.white,
            colors.skyTop,
          ),
          greaterThan(7),
          reason: '$prahar',
        );
      }
    });

    testWidgets('goes back when asked, and once when the day is over', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.byType(DiyaLink));
      expect(backs, 1);
      journey.deliver(begun(firstDay: 8, logs: {8: closedLog(8, on: 1)}));
      await atNow(tester.pump);
      await atNow(tester.pump);
      expect(backs, 2);
      expect(find.text(_build), findsOne, reason: 'while it slides away');
    });

    testWidgets('can be tried again when nothing can be read', (tester) async {
      sittings.fail();
      await open(tester);
      sittings.deliver([]);
      await tap(tester, 'Try again');
      expect(find.text('Begin'), findsOne);
    });
  });
}
