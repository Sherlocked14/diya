import 'dart:math';
import 'dart:ui' as ui;

import 'package:clock/clock.dart';
import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/presentation/cubits/pond_cubit.dart';
import 'package:diya/features/journey/presentation/pages/pond_page.dart';
import 'package:diya/features/journey/presentation/widgets/lake_painter.dart';
import 'package:diya/features/journey/presentation/widgets/pond_flower.dart';
import 'package:diya/shared/widgets/sky.dart';
import 'package:diya/shared/widgets/unreadable_page.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/contrast.dart';
import '../../../helpers/fake_repositories.dart';
import '../../../helpers/fake_sitting_repository.dart';
import '../../../helpers/fonts.dart';
import '../../../helpers/haptics.dart';
import '../../../helpers/lifecycle.dart';
import '../../../helpers/plan_days.dart';
import '../../../helpers/reading.dart';
import '../../../helpers/screen.dart';

void main() {
  final ten = DateTime(2027, 1, 1, 10);
  DateTime after(int minutes) => ten.add(Duration(minutes: minutes));

  late FakePlanRepository plan;
  late FakeJourneyRepository journey;
  late FakeSittingRepository sittings;
  late DateTime now;
  late int backs;

  setUpAll(loadFonts);

  setUp(() {
    plan = FakePlanRepository()..deliver();
    journey = FakeJourneyRepository()..deliver(begun(firstDay: 8));
    sittings = FakeSittingRepository();
    now = after(600);
    backs = 0;
  });

  Future<void> atNow(Future<void> Function() run) =>
      withClock(Clock(() => now), run);

  /// The page is never settled, because its water does not stop.
  Future<void> open(
    WidgetTester tester, [
    List<Sitting>? all,
    Prahar prahar = Prahar.bihag,
  ]) => atNow(() async {
    if (all != null) sittings.deliver(all);
    // The hour of the page is that of the phone.
    now = DateTime(2027, 1, 1, _hourOf(prahar));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => MomentCubit()),
          BlocProvider(create: (_) => PondCubit(plan, journey, sittings)),
        ],
        child: BlocBuilder<MomentCubit, Object>(
          builder: (context, _) => MaterialApp(
            theme: AppTheme.of(context.read<MomentCubit>().state.prahar),
            themeAnimationDuration: Duration.zero,
            home: PondPage(onBack: () => backs++),
          ),
        ),
      ),
    );
    await tester.pump();
  });

  /// Two on day 8, one of them half open, and one on day 9.
  List<Sitting> few() => [
    sittingAt(after(-900)),
    sittingAt(after(-800), targetId: 'd08-practise', stopped: 20),
    sittingAt(after(-700), day: 9, targetId: 'd09-build', minutes: 90),
  ];

  List<Sitting> many() {
    final random = Random(5);
    return [
      for (var i = 0; i < 110; i++)
        sittingAt(
          after(i * 100 - 20000),
          day: 1 + i ~/ 5,
          targetId: 'd${'${1 + i ~/ 5}'.padLeft(2, '0')}-build',
          minutes: const [15, 25, 45, 60, 90][random.nextInt(5)],
          stopped: random.nextInt(5) == 0 ? 10 : null,
        ),
    ];
  }

  String text(int day, String id) =>
      planDay(day).targets.singleWhere((target) => target.id == id).text;

  Finder flower(String words) => find.descendant(
    of: find.bySemanticsLabel(words),
    matching: find.byType(PondFlower),
  );

  Future<void> tap(WidgetTester tester, String words) async {
    await tester.ensureVisible(flower(words));
    await tester.pump();
    await tester.tap(flower(words));
    await tester.pump();
  }

  testWidgets('shows the days, the newest first, each with its time', (
    tester,
  ) async {
    setScreen(tester, const Size(360, 2000));
    await open(tester, few());
    final shown = [
      'Your pond',
      '3 lotuses, 2 h 35 min',
      'Day 9, ${planDay(9).title}',
      '1 h 30 min',
      'Day 8, ${planDay(8).title}',
      '1 h 5 min',
    ];
    final tops = [
      for (final words in shown) tester.getTopLeft(find.text(words)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.byType(PondFlower), findsNWidgets(3));
  });

  testWidgets('one lotus is one lotus, and before that there are words', (
    tester,
  ) async {
    await open(tester, [sittingAt(ten)]);
    expect(find.text('1 lotus, 45 min'), findsOneWidget);
    await open(tester, []);
    expect(find.text('Each sitting leaves a lotus here.'), findsOneWidget);
  });

  testWidgets('a tap says which one it is, one at a time', (tester) async {
    setScreen(tester, const Size(360, 2000));
    final felt = recordHaptics(tester);
    await open(tester, few());
    final build = '45 minutes with ${text(8, 'd08-build')}';
    final practise = '20 of 45 minutes with ${text(8, 'd08-practise')}';
    final nine = '90 minutes with ${text(9, 'd09-build')}';
    expect(find.text(build), findsNothing);

    await tap(tester, build);
    expect(find.text(build), findsOneWidget);
    expect(find.text('1 h 5 min'), findsNothing);
    expect(find.text('1 h 30 min'), findsOneWidget);
    await tap(tester, practise);
    expect(find.text(practise), findsOneWidget);
    expect(find.text(build), findsNothing);
    await tap(tester, nine);
    expect(find.text(nine), findsOneWidget);
    expect(find.text('1 h 5 min'), findsOneWidget);
    await tap(tester, nine);
    expect(find.text('1 h 30 min'), findsOneWidget);
    expect(felt, [tick, tick, tick, tick]);
  });

  testWidgets('a tap moves nothing, also where the words need two lines', (
    tester,
  ) async {
    setScreen(tester, const Size(360, 2000));
    await open(tester, [
      sittingAt(after(-900), day: 1, targetId: 'd01-build'),
      sittingAt(after(-800), day: 15, targetId: 'd15-sync-offline-entry'),
    ]);
    final below = find.text('Day 1, ${planDay(1).title}');
    final before = tester.getTopLeft(below);
    final words = '45 minutes with ${text(15, 'd15-sync-offline-entry')}';
    await tap(tester, words);
    expect(tester.getSize(find.text(words)).height, 48);
    expect(tester.getTopLeft(below), before);
  });

  testWidgets('follows a lotus that opens', (tester) async {
    setScreen(tester, const Size(360, 2000));
    sittings.deliver([
      sittingAt(DateTime(2027, 1, 1, 22, 50)),
      sittingAt(DateTime(2027, 1, 1, 23, 50), targetId: 'd08-practise'),
    ]);
    await open(tester);
    now = DateTime(2027, 1, 2);
    await atNow(() async {
      leaveAndComeBack(tester);
      await tester.pump();
    });
    final practise = text(8, 'd08-practise');
    await tap(tester, '10 of 45 minutes with $practise');
    PondFlower shown() =>
        tester.widget(flower('10 of 45 minutes with $practise'));
    final before = shown().openness;
    final places = tester.widgetList(find.byType(Positioned)).length;
    final beside = tester.getRect(
      flower('45 minutes with ${text(8, 'd08-build')}'),
    );

    now = DateTime(2027, 1, 2, 0, 1);
    await atNow(() => tester.pump(const Duration(minutes: 1)));
    final words = '11 of 45 minutes with $practise';
    expect(find.text(words), findsOneWidget);
    expect(
      tester.widget<PondFlower>(flower(words)).openness,
      greaterThan(before),
    );
    expect(tester.widgetList(find.byType(Positioned)).length, places);
    expect(
      tester.getRect(flower('45 minutes with ${text(8, 'd08-build')}')),
      beside,
    );
  });

  testWidgets('lets go of every picture it no longer shows', (tester) async {
    final alive = <ui.Image>{};
    ui.Image.onCreate = alive.add;
    ui.Image.onDispose = alive.remove;
    addTearDown(() => ui.Image.onCreate = ui.Image.onDispose = null);

    await open(tester, many());
    final first = alive.length;
    expect(first, inInclusiveRange(1, 30));
    for (final down in [-600.0, 600.0]) {
      for (var i = 0; i < 20; i++) {
        await tester.drag(find.byType(CustomScrollView), Offset(0, down));
        await tester.pump();
        expect(alive.length, lessThan(30));
      }
    }
    await tester.pumpWidget(const SizedBox());
    expect(alive, isEmpty);

    // A new hour and a lotus that has opened further take new pictures.
    setScreen(tester, const Size(360, 2000));
    await open(tester, few());
    expect(alive, hasLength(3));
    for (final hour in [0, 3, 6]) {
      now = DateTime(2027, 1, 2, hour);
      await atNow(() async {
        tester.element(find.byType(PondPage)).read<MomentCubit>().refresh();
        sittings.deliver([
          ...few().take(2),
          sittingAt(after(-700), day: 9, minutes: 90, stopped: 10 + hour),
        ]);
        await tester.pump();
        await tester.pump();
      });
      expect(alive, hasLength(3), reason: 'at $hour');
    }
  });

  testWidgets('the water moves only while it is seen', (tester) async {
    Future<int> beats() async {
      var count = 0;
      void add() => count++;
      final seconds =
          tester.widget<PondFlower>(find.byType(PondFlower).first).seconds
            ..addListener(add);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      seconds.removeListener(add);
      return count;
    }

    await open(tester, few());
    expect(await beats(), greaterThan(28));
    setReduceMotion(tester, on: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pump();
    expect(await beats(), 0);
  });

  final lake = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter is LakePainter,
    skipOffstage: false,
  );

  testWidgets('the lake is not drawn once it has scrolled away', (
    tester,
  ) async {
    /// A picture that is out of sight waits to be drawn until it is back.
    Future<bool> isDrawn() async {
      await tester.pump(const Duration(milliseconds: 100));
      return !tester.renderObject(lake).debugNeedsPaint;
    }

    await open(tester, many());
    expect(await isDrawn(), isTrue);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1500));
    await tester.pump();
    expect(await isDrawn(), isFalse);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 1500));
    await tester.pump();
    expect(await isDrawn(), isTrue);
  });

  testWidgets('the lake stays under its words when the phone is turned', (
    tester,
  ) async {
    for (final count in [1, 2, 3]) {
      setScreen(tester, const Size(800, 360));
      await open(tester, few().take(count).toList());
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await tester.pump();
      tester.view.physicalSize = const Size(360, 800);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final scrolled = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position
          .pixels;
      expect(tester.getTopLeft(lake).dy, -scrolled, reason: '$count');
    }
  });

  testWidgets('a lotus that is told about can disappear', (tester) async {
    setScreen(tester, const Size(360, 2000));
    await open(tester, [
      sittingAt(after(-900)),
      sittingAt(DateTime(2027, 1, 1, 20, 50), targetId: 'd08-practise'),
    ]);
    await tap(tester, '10 of 45 minutes with ${text(8, 'd08-practise')}');
    now = DateTime(2027, 1, 1, 20);
    await atNow(() async {
      leaveAndComeBack(tester);
      await tester.pump();
    });
    expect(tester.takeException(), isNull);
    expect(find.byType(PondFlower), findsOneWidget);
    expect(find.text('45 min'), findsOneWidget);
  });

  testWidgets('the lake scrolls with the words on it', (tester) async {
    await open(tester, many());
    final title = find.text('Your pond');
    final apart = tester.getTopLeft(title) - tester.getTopLeft(lake);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -150));
    await tester.pump();
    expect(tester.getTopLeft(lake).dy, lessThan(-50));
    expect(tester.getTopLeft(title) - tester.getTopLeft(lake), apart);
  });

  testWidgets('a new hour draws the lotuses in its own colours', (
    tester,
  ) async {
    await open(tester, few());
    final night = await _picture(tester, find.byType(PondFlower).first);
    now = DateTime(2027, 1, 2, _hourOf(Prahar.sarang));
    await atNow(() async {
      tester.element(find.byType(PondPage)).read<MomentCubit>().refresh();
      await tester.pump();
      await tester.pump();
    });
    expect(await _picture(tester, find.byType(PondFlower).first), isNot(night));
  });

  testWidgets('every word can be read on the water, at every hour', (
    tester,
  ) async {
    for (final prahar in Prahar.values) {
      final colors = DiyaColors.of(prahar);
      for (final color in [colors.soft, colors.gold]) {
        expect(
          contrast(color, colors.wall),
          greaterThanOrEqualTo(4.5),
          reason: '$prahar, on the pond',
        );
      }
      for (final size in const [Size(320, 640), Size(360, 780)]) {
        setScreen(tester, size);
        await open(tester, few(), prahar);
        final at = await _lake(tester, prahar, tester.getSize(lake));
        for (final (words, color, least) in [
          ('Your pond', colors.cream, 3.0),
          ('3 lotuses, 2 h 35 min', colors.cream, 4.5),
        ]) {
          final box = tester.getRect(find.text(words));
          final shown = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: find.text(words),
              matching: find.byType(RichText),
            ),
          );
          expect(shown.text.style!.color, color, reason: words);
          expect(
            contrast(color, at(box.topRight - const Offset(4, -6))),
            greaterThanOrEqualTo(least),
            reason: '$prahar, $size, $words',
          );
        }
      }
    }
  });

  testWidgets('the status icons follow the sky as it scrolls away', (
    tester,
  ) async {
    Brightness? icons() => SystemChrome.latestStyle?.statusBarIconBrightness;

    await open(tester, many(), Prahar.sarang);
    await tester.pump();
    expect(icons(), Brightness.dark);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pump();
    await tester.pump();
    expect(icons(), Brightness.light);
  });

  testWidgets('fits every screen and text size', (tester) async {
    for (final (size, scale) in screens) {
      setScreen(tester, size, textScale: scale);
      // A single day, because the page builds only the days near the screen.
      await open(tester, few().sublist(2));
      await expectReadable(tester, size, reason: '$size at $scale');
      await tap(tester, '90 minutes with ${text(9, 'd09-build')}');
      await expectReadable(tester, size, reason: '$size at $scale, told');
    }
  });

  testWidgets('a screen reader hears the day before its lotuses', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    setScreen(tester, const Size(360, 2000));
    await open(tester, few());
    final heard = <String>[];
    void hear(SemanticsNode node) {
      if (node.label.isNotEmpty) heard.add(node.label);
      node
          .debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder)
          .forEach(hear);
    }

    hear(tester.semantics.find(find.byType(PondPage)));
    expect(heard, [
      'Back',
      'Your pond',
      '3 lotuses, 155 minutes',
      'Day 9, ${planDay(9).title}',
      '90 minutes',
      '90 minutes with ${text(9, 'd09-build')}',
      'Day 8, ${planDay(8).title}',
      '65 minutes',
      '45 minutes with ${text(8, 'd08-build')}',
      '20 of 45 minutes with ${text(8, 'd08-practise')}',
    ]);
    expect(
      tester.getSemantics(
        find.bySemanticsLabel('90 minutes with ${text(9, 'd09-build')}'),
      ),
      matchesSemantics(
        label: '90 minutes with ${text(9, 'd09-build')}',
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

  testWidgets('goes back', (tester) async {
    await open(tester, few());
    await tester.tap(find.text('Back'));
    expect(backs, 1);
  });

  testWidgets('says when it cannot be read, and can try again', (tester) async {
    sittings.fail();
    await open(tester);
    await tester.pump();
    expect(find.byType(UnreadablePage), findsOneWidget);
    sittings.deliver(few());
    await atNow(() async {
      await tester.tap(find.text('Try again'));
      await tester.pump();
      await tester.pump();
    });
    expect(find.text('Your pond'), findsOneWidget);
  });
}

/// An hour of the day that belongs to [prahar].
int _hourOf(Prahar prahar) => prahar.index * 3;

Future<Uint8List> _picture(WidgetTester tester, Finder finder) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.ancestor(of: finder, matching: find.byType(RepaintBoundary)).first,
  );
  final data = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData();
    image.dispose();
    return bytes;
  });
  return Uint8List.sublistView(data!);
}

/// The colours of the lake alone, without the words on it.
Future<Color Function(Offset at)> _lake(
  WidgetTester tester,
  Prahar prahar,
  Size size,
) async {
  final recorder = ui.PictureRecorder();
  LakePainter(
    sky: Sky.of(prahar),
    openness: () => 0.3,
    seconds: const AlwaysStoppedAnimation<double>(0),
  ).paint(Canvas(recorder), size);
  final width = size.width.toInt();
  final data = await tester.runAsync(() async {
    final image = recorder.endRecording().toImageSync(
      width,
      size.height.toInt(),
    );
    final bytes = await image.toByteData();
    image.dispose();
    return bytes;
  });
  Color at(Offset point) {
    final i = (point.dy.toInt() * width + point.dx.toInt()) * 4;
    return Color.fromARGB(
      255,
      data!.getUint8(i),
      data.getUint8(i + 1),
      data.getUint8(i + 2),
    );
  }

  return at;
}
