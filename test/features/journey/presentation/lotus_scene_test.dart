import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/presentation/widgets/lake_frame.dart';
import 'package:diya/features/journey/presentation/widgets/lake_painter.dart';
import 'package:diya/features/journey/presentation/widgets/lotus_painter.dart';
import 'package:diya/features/journey/presentation/widgets/lotus_scene.dart';
import 'package:diya/shared/widgets/sky.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/lifecycle.dart';
import '../../../helpers/pump_diya.dart';

void main() {
  const canvas = Size(390, 700);
  const daylight = [
    Prahar.bhairav,
    Prahar.todi,
    Prahar.sarang,
    Prahar.bhimpalasi,
  ];

  group('the drawing', () {
    testWidgets('a flame stands only in an open lotus', (tester) async {
      const heart = Offset(195, 508);
      for (final prahar in Prahar.values) {
        for (final openness in [0.0, 0.3]) {
          final at = await _paint(tester, prahar, openness);
          expect(_isFlame(at(heart)), isFalse, reason: '$prahar, $openness');
        }
        final open = await _paint(tester, prahar, 1);
        expect(_isFlame(open(heart)), isTrue, reason: '$prahar, open');
      }
    });

    testWidgets('the petals spread', (tester) async {
      const beside = Offset(110, 560);
      for (final prahar in Prahar.values) {
        final bud = await _paint(tester, prahar, 0);
        final open = await _paint(tester, prahar, 1);
        expect(
          open(beside).r - bud(beside).r,
          greaterThan(0.2),
          reason: '$prahar',
        );
        // A bud stands closed over the middle.
        expect(bud(const Offset(195, 520)).r, greaterThan(0.5));
      }
    });

    testWidgets('the sun crosses the sky as it opens', (tester) async {
      for (final prahar in Prahar.values) {
        final sun = DiyaColors.of(prahar).sun;
        const left = Offset(84, 250);
        const top = Offset(195, 158);
        const right = Offset(306, 250);
        for (final (openness, place) in [
          (0.0, left),
          (0.5, top),
          (1.0, right),
        ]) {
          final at = await _paint(tester, prahar, openness);
          for (final other in [left, top, right]) {
            expect(
              at(other) == sun,
              other == place,
              reason: '$prahar, $openness, $other',
            );
          }
        }
      }
    });

    testWidgets('every hour uses its own colours', (tester) async {
      for (final prahar in Prahar.values) {
        final colors = DiyaColors.of(prahar);
        final at = await _paint(tester, prahar, 0);
        _expectNear(at(const Offset(380, 2)), colors.skyTop, '$prahar, sky');
        _expectNear(at(const Offset(4, 698)), colors.wall, '$prahar, water');
      }
    });

    testWidgets('fireflies come out in the dark, and gather as it opens', (
      tester,
    ) async {
      Future<int> glows(Prahar prahar, double openness) async {
        final painter = LotusPainter(
          colors: DiyaColors.of(prahar),
          openness: () => openness,
          seconds: const AlwaysStoppedAnimation<double>(9),
        );
        final counted = _CountingCanvas();
        painter.paint(counted, canvas);
        return counted.circles;
      }

      for (final prahar in Prahar.values) {
        final isDay = daylight.contains(prahar);
        expect(await glows(prahar, 0), isDay ? 0 : 4, reason: '$prahar');
        expect(await glows(prahar, 1), isDay ? 0 : 13, reason: '$prahar');
      }
    });

    testWidgets('it fills any shape, with the whole lotus in it', (
      tester,
    ) async {
      for (final size in const [
        Size(320, 120),
        Size(320, 200),
        Size(360, 500),
        Size(480, 700),
        Size(900, 300),
        Size(360, 1000),
      ]) {
        final at = await _paint(tester, Prahar.todi, 1, size: size);
        for (final x in [1.0, size.width / 2, size.width - 1]) {
          for (final y in [1.0, size.height / 2, size.height - 1]) {
            expect(at(Offset(x, y)).a, 1, reason: '$size at $x, $y');
          }
        }
        final view = LakeFrame.of(size).view;
        expect(view.left, lessThanOrEqualTo(45), reason: '$size');
        expect(view.right, greaterThanOrEqualTo(345), reason: '$size');
        expect(view.top, lessThan(LakeFrame.horizon - 200), reason: '$size');
      }
    });
  });

  group('the movement', () {
    LakePainter painter(WidgetTester tester) =>
        tester
                .widget<CustomPaint>(
                  find.descendant(
                    of: find.byType(LotusScene),
                    matching: find.byType(CustomPaint),
                  ),
                )
                .painter!
            as LakePainter;

    var openness = 0.0;
    setUp(() => openness = 0);

    Future<void> pump(
      WidgetTester tester, {
      Prahar prahar = Prahar.bhairav,
      bool reduceMotion = false,
      bool isShown = true,
    }) => pumpDiya(
      tester,
      SizedBox(
        height: 500,
        child: TickerMode(
          enabled: isShown,
          child: LotusScene(prahar: prahar, openness: () => openness),
        ),
      ),
      reduceMotion: reduceMotion,
    );

    /// How many pictures are drawn in the next second.
    Future<int> pictures(WidgetTester tester) async {
      var count = 0;
      void add() => count++;
      final seconds = painter(tester).seconds..addListener(add);
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(microseconds: 8333));
      }
      seconds.removeListener(add);
      return count;
    }

    testWidgets('is drawn 30 times a second', (tester) async {
      await pump(tester);
      expect(await pictures(tester), inInclusiveRange(29, 31));
      expect(isMoving(tester), isFalse, reason: 'no ticker at full speed');
    });

    testWidgets('is still with reduced motion, but follows the time', (
      tester,
    ) async {
      await pump(tester, reduceMotion: true);
      expect(await pictures(tester), 0);
      final scene = find.byType(LotusScene);
      final before = await _picture(tester, scene);
      openness = 1;
      await pump(tester, reduceMotion: true);
      expect(await _picture(tester, scene), isNot(before));
    });

    testWidgets('stops when motion is reduced meanwhile', (tester) async {
      await pump(tester);
      await pictures(tester);
      await pump(tester, reduceMotion: true);
      expect(await pictures(tester), 0);
      await pump(tester);
      expect(await pictures(tester), greaterThan(28));
    });

    testWidgets('rests while another page covers it', (tester) async {
      await pump(tester, isShown: false);
      expect(await pictures(tester), 0);
      await pump(tester);
      expect(await pictures(tester), greaterThan(28));
    });

    testWidgets('rests while the app is out of sight', (tester) async {
      await pump(tester);
      [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
      ].forEach(tester.binding.handleAppLifecycleStateChanged);
      expect(await pictures(tester), 0);
      leaveAndComeBack(tester);
      expect(await pictures(tester), greaterThan(28));
    });

    testWidgets('the hour fades over 900 ms', (tester) async {
      await pump(tester, prahar: Prahar.lalit);
      await pump(tester);
      expect(painter(tester).sky, Sky.of(Prahar.lalit));
      await tester.pump(const Duration(milliseconds: 450));
      expect(painter(tester).sky, isNot(Sky.of(Prahar.lalit)));
      expect(painter(tester).sky, isNot(Sky.of(Prahar.bhairav)));
      await tester.pump(const Duration(milliseconds: 451));
      expect(painter(tester).sky, Sky.of(Prahar.bhairav));
    });

    testWidgets('the hour fades in step with the page', (tester) async {
      Widget at(Prahar prahar) => MaterialApp(
        theme: AppTheme.of(prahar),
        themeAnimationDuration: const Duration(milliseconds: 900),
        home: LotusScene(prahar: prahar, openness: () => 0),
      );
      await tester.pumpWidget(at(Prahar.lalit));
      await tester.pumpWidget(at(Prahar.bhairav));
      for (var i = 0; i < 9; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        final page = tester.element(find.byType(LotusScene)).colors.wall;
        _expectNear(painter(tester).sky.colors.wall, page, '$i');
      }
    });

    testWidgets('and at once with reduced motion', (tester) async {
      await pump(tester, prahar: Prahar.lalit, reduceMotion: true);
      await pump(tester, reduceMotion: true);
      expect(painter(tester).sky, Sky.of(Prahar.bhairav));
      expect(isMoving(tester), isFalse);
    });

    testWidgets('a screen reader hears nothing of it', (tester) async {
      await pump(tester);
      final node = tester.getSemantics(find.byType(LotusScene));
      expect(node.label, isEmpty);
      expect(node.childrenCount, 0);
    });
  });
}

/// The flame is far more yellow than any petal.
bool _isFlame(Color color) => color.r > 0.9 && color.g - color.b > 0.35;

void _expectNear(Color found, Color wanted, String reason) {
  for (final (a, b) in [
    (found.r, wanted.r),
    (found.g, wanted.g),
    (found.b, wanted.b),
  ]) {
    expect(a, closeTo(b, 0.03), reason: reason);
  }
}

Future<Color Function(Offset at)> _paint(
  WidgetTester tester,
  Prahar prahar,
  double openness, {
  Size size = const Size(390, 700),
}) async {
  final sky = Sky.of(prahar);
  const seconds = AlwaysStoppedAnimation<double>(9);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  LakePainter(
    sky: sky,
    openness: () => openness,
    seconds: seconds,
  ).paint(canvas, size);
  LotusPainter(
    colors: sky.colors,
    openness: () => openness,
    seconds: seconds,
  ).paint(canvas, size);
  final width = size.width.toInt();
  final data = await tester.runAsync(() async {
    final image = recorder.endRecording().toImageSync(
      width,
      size.height.toInt(),
    );
    return await image.toByteData();
  });
  Color at(Offset point) {
    final i = (point.dy.toInt() * width + point.dx.toInt()) * 4;
    return Color.fromARGB(
      data!.getUint8(i + 3),
      data.getUint8(i),
      data.getUint8(i + 1),
      data.getUint8(i + 2),
    );
  }

  return at;
}

/// What [finder] looks like on screen, to tell two pictures apart.
Future<int> _picture(WidgetTester tester, Finder finder) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.descendant(of: finder, matching: find.byType(RepaintBoundary)).first,
  );
  final data = await tester.runAsync(() async {
    final image = await boundary.toImage();
    return await image.toByteData();
  });
  return Object.hashAll(Uint8List.sublistView(data!));
}

/// Counts the fireflies, which are the only circles in the lotus's picture.
class _CountingCanvas extends Fake implements Canvas {
  int circles = 0;

  @override
  void drawCircle(Offset center, double radius, Paint paint) => circles++;

  @override
  void noSuchMethod(Invocation invocation) {}
}
