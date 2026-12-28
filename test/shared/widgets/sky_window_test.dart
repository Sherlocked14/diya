import 'dart:ui' as ui;

import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/shared/widgets/sky.dart';
import 'package:diya/shared/widgets/sky_painter.dart';
import 'package:diya/shared/widgets/sky_window.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/plan_json.dart';
import '../../helpers/pump_diya.dart';

void main() {
  SkyPainter painter(WidgetTester tester) =>
      tester
              .widget<CustomPaint>(
                find.descendant(
                  of: find.byType(SkyWindow),
                  matching: find.byType(CustomPaint),
                ),
              )
              .painter!
          as SkyPainter;

  Future<void> pump(
    WidgetTester tester,
    List<bool> lamps, {
    Prahar prahar = Prahar.bhairav,
    String title = 'SyncKit',
    bool reduceMotion = false,
    double width = 360,
    double textScale = 1,
  }) => pumpDiya(
    tester,
    SkyWindow(prahar: prahar, title: title, lamps: lamps),
    reduceMotion: reduceMotion,
    width: width,
    textScale: textScale,
  );

  const milliseconds = Duration(milliseconds: 1);

  group('the drawing', () {
    testWidgets('keeps its shape at any width', (tester) async {
      for (final width in [320.0, 340.0, 412.0]) {
        await pump(tester, [], width: width);
        expect(
          tester.getSize(find.byType(SkyWindow)).height,
          closeTo(width * 356 / 340, 0.01),
        );
      }
    });

    test('each hour has its own sun and stars', () {
      expect(Sky.of(Prahar.malkauns).sunAt, const Offset(198, 80));
      expect(Sky.of(Prahar.malkauns).starOpacity, 1);
      expect(Sky.of(Prahar.lalit).sunAt, const Offset(262, 206));
      expect(Sky.of(Prahar.lalit).starOpacity, 0.6);
      expect(Sky.of(Prahar.bhairav).sunAt, const Offset(96, 222));
      expect(Sky.of(Prahar.todi).sunAt, const Offset(78, 186));
      expect(Sky.of(Prahar.sarang).sunAt, const Offset(170, 86));
      expect(Sky.of(Prahar.bhimpalasi).sunAt, const Offset(258, 190));
      expect(Sky.of(Prahar.yaman).sunAt, const Offset(250, 226));
      expect(Sky.of(Prahar.bihag).sunAt, const Offset(140, 82));
      expect(Sky.of(Prahar.bihag).starOpacity, 0.85);
      for (final day in Prahar.values.sublist(2, 7)) {
        expect(Sky.of(day).starOpacity, 0, reason: day.name);
      }
    });

    test('fading starts and ends on exactly the two skies', () {
      final from = Sky.of(Prahar.lalit);
      final to = Sky.of(Prahar.bhairav);
      expect(Sky.lerp(from, to, 0), from);
      expect(Sky.lerp(from, to, 1), to);
    });

    testWidgets('paints the sky, hills, sun and lamps in their places', (
      tester,
    ) async {
      final colors = DiyaColors.of(Prahar.bhairav);
      final at = await _paint(tester, Prahar.bhairav, const [1, 0]);

      expect(at(10, 10).a, 0, reason: 'outside the arch');
      expect(at(60, 110).a, 0, reason: 'above the shoulder of the arch');
      expect(at(96, 222), colors.sun);
      expect(at(170, 266), colors.hills[0]);
      expect(at(170, 292), colors.hills[1]);
      expect(at(170, 325), colors.hills[2]);
      expect(at(170, 25).r, closeTo(colors.gold.r, 0.1), reason: 'the tip');
      // Two lamps stand at 151 and 189, 38 apart.
      expect(at(151, 326), _flame, reason: 'a flame');
      expect(at(151, 338), colors.clay, reason: 'a lit bowl');
      expect(at(189, 326), colors.hills[2], reason: 'no flame');
      expect(at(189, 338), const Color(0xFF2A1220), reason: 'an unlit bowl');
    });

    testWidgets('the sky runs from its top colour to its bottom colour', (
      tester,
    ) async {
      for (final prahar in Prahar.values) {
        final colors = DiyaColors.of(prahar);
        final at = await _paint(tester, prahar, const []);
        for (final y in [50.0, 230.0]) {
          final expected = Color.lerp(
            colors.skyTop,
            colors.skyBottom,
            y / 356,
          )!;
          final painted = at(170, y);
          for (final (found, wanted) in [
            (painted.r, expected.r),
            (painted.g, expected.g),
            (painted.b, expected.b),
          ]) {
            expect(found, closeTo(wanted, 0.012), reason: '$prahar at $y');
          }
        }
      }
    });

    testWidgets('stars are out at night and gone by day', (tester) async {
      const star = Color(0xFFF3ECD4);
      final midnight = await _paint(tester, Prahar.malkauns, const []);
      final dawn = await _paint(tester, Prahar.lalit, const []);
      final day = await _paint(tester, Prahar.bhairav, const []);
      for (final (x, y) in [
        (112.0, 96.0),
        (140.0, 72.0),
        (238.0, 104.0),
        (66.0, 172.0),
        (272.0, 182.0),
        (118.0, 200.0),
        (214.0, 212.0),
      ]) {
        final reason = 'the star at $x, $y';
        expect(midnight(x, y), star, reason: reason);
        final sky = dawn(x, y - 5).r;
        expect(dawn(x, y).r, closeTo(sky * 0.4 + star.r * 0.6, 0.03));
        expect(day(x, y).r, closeTo(day(x, y - 5).r, 0.02), reason: reason);
      }
    });

    testWidgets('a growing flame stands on its bowl', (tester) async {
      final hill = DiyaColors.of(Prahar.bhairav).hills[2];
      // The bowl's rim is at 334, and a full flame reaches from 332 to 318.
      final small = await _paint(tester, Prahar.bhairav, const [0.5]);
      expect(small(170, 330), _flame);
      expect(small(170, 326.5), _flame);
      expect(small(170, 323), hill, reason: 'only half as high');

      final full = await _paint(tester, Prahar.bhairav, const [1]);
      expect(full(170, 330), _flame);
      expect(full(170, 323), _flame);

      final past = await _paint(tester, Prahar.bhairav, const [1.2]);
      expect(past(170, 317), _flame);
      expect(full(170, 317), isNot(_flame));
    });

    test('repaints only for a new sky or flame', () {
      final sky = Sky.of(Prahar.todi);
      SkyPainter paint(Sky sky, List<double> flames) =>
          SkyPainter(sky: sky, flames: flames);
      final old = paint(sky, [1, 0]);

      expect(paint(Sky.of(Prahar.todi), [1, 0]).shouldRepaint(old), isFalse);
      expect(paint(sky, [1, 1]).shouldRepaint(old), isTrue);
      expect(paint(sky, [1]).shouldRepaint(old), isTrue);
      expect(paint(Sky.of(Prahar.sarang), [1, 0]).shouldRepaint(old), isTrue);
    });
  });

  group('lighting', () {
    testWidgets('lamps already lit do not animate', (tester) async {
      await pump(tester, [true, false]);

      expect(painter(tester).flames, [1, 0]);
      expect(isMoving(tester), isFalse);
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('a new flame grows from small, past full, to full', (
      tester,
    ) async {
      await pump(tester, [true, false]);
      await pump(tester, [true, true]);
      expect(painter(tester).flames, [1, closeTo(0.1, 0.001)]);

      await tester.pump(milliseconds * 350);
      expect(painter(tester).flames.last, greaterThan(1));
      expect(painter(tester).flames.first, 1);

      await tester.pump(milliseconds * 340);
      expect(isMoving(tester), isTrue);
      await tester.pump(milliseconds * 11);
      await tester.pump();
      expect(painter(tester).flames, [1, 1]);
      expect(isMoving(tester), isFalse);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('unlighting is immediate, even while the flame grows', (
      tester,
    ) async {
      await pump(tester, [false]);
      await pump(tester, [true]);
      await tester.pump(milliseconds * 200);
      await pump(tester, [false]);

      expect(painter(tester).flames, [0]);
      expect(isMoving(tester), isFalse);
    });

    testWidgets('the lamps of another day are not newly lit', (tester) async {
      await pump(tester, [false, false]);
      await pump(tester, [true, false], title: 'Spectrum');
      expect(painter(tester).flames, [1, 0]);
      expect(isMoving(tester), isFalse);
    });

    testWidgets('a lamp taken away while flames grow leaves nothing running', (
      tester,
    ) async {
      await pump(tester, [false, false, true]);
      await pump(tester, [true, false, true]);
      await tester.pump(milliseconds * 100);
      await pump(tester, [true, true]);

      expect(painter(tester).flames, [1, 1]);
      expect(isMoving(tester), isFalse);
    });
  });

  group('the hour', () {
    testWidgets('fades over 900 ms with the title', (tester) async {
      Color ink() => tester
          .renderObject<RenderParagraph>(find.text('SyncKit'))
          .text
          .style!
          .color!;
      final from = Sky.of(Prahar.lalit);
      final to = Sky.of(Prahar.bhairav);

      await pump(tester, [], prahar: Prahar.lalit);
      expect(painter(tester).sky, from);
      await pump(tester, []);
      expect(painter(tester).sky, from);

      await tester.pump(milliseconds * 450);
      final middle = painter(tester).sky;
      expect(middle.starOpacity, inExclusiveRange(0, 0.6));
      expect(middle.sunAt.dx, inExclusiveRange(96, 262));
      expect(ink(), middle.colors.ink);

      await tester.pump(milliseconds * 440);
      expect(isMoving(tester), isTrue);
      await tester.pump(milliseconds * 11);
      await tester.pump();
      expect(painter(tester).sky, to);
      expect(ink(), to.colors.ink);
      expect(isMoving(tester), isFalse);
    });

    testWidgets('a change during a fade starts from what is shown', (
      tester,
    ) async {
      await pump(tester, [], prahar: Prahar.lalit);
      await pump(tester, []);
      await tester.pump(milliseconds * 300);
      final shown = painter(tester).sky;
      await pump(tester, [], prahar: Prahar.todi);

      expect(painter(tester).sky, shown);
      await tester.pumpAndSettle();
      expect(painter(tester).sky, Sky.of(Prahar.todi));
    });
  });

  group('reduced motion', () {
    testWidgets('changes at once, with no ticker', (tester) async {
      await pump(tester, [false], reduceMotion: true);
      await pump(tester, [true], prahar: Prahar.yaman, reduceMotion: true);

      expect(painter(tester).flames, [1]);
      expect(painter(tester).sky, Sky.of(Prahar.yaman));
      expect(isMoving(tester), isFalse);
    });

    testWidgets('turned on halfway, it ends the movement', (tester) async {
      await pump(tester, [false]);
      await pump(tester, [true], prahar: Prahar.yaman);
      await tester.pump(milliseconds * 200);
      expect(isMoving(tester), isTrue);
      await pump(tester, [true], prahar: Prahar.yaman, reduceMotion: true);

      expect(painter(tester).flames, [1]);
      expect(painter(tester).sky, Sky.of(Prahar.yaman));
      expect(isMoving(tester), isFalse);
    });

    testWidgets('turned on together with a change, nothing moves', (
      tester,
    ) async {
      await pump(tester, [false]);
      await pump(tester, [true], prahar: Prahar.yaman, reduceMotion: true);

      expect(painter(tester).flames, [1]);
      expect(isMoving(tester), isFalse);
    });
  });

  testWidgets('leaving the screen halfway stops everything', (tester) async {
    await pump(tester, [false]);
    await pump(tester, [true]);
    await tester.pump(milliseconds * 100);
    await pumpDiya(tester, const SizedBox());
    expect(tester.takeException(), isNull);

    await pump(tester, []);
    await pump(tester, [], prahar: Prahar.yaman);
    await tester.pump(milliseconds * 100);
    await pumpDiya(tester, const SizedBox());
    expect(tester.takeException(), isNull);
  });

  group('the title', () {
    testWidgets('sits where the design puts it', (tester) async {
      await pump(tester, [], title: 'Vault', width: 380);

      final title = tester.getRect(find.text('Vault'));
      final caption = tester.getRect(find.text(Prahar.bhairav.caption));
      expect(title.top, closeTo(128, 0.01));
      expect(title.height, 50);
      expect(title.center.dx, closeTo(190, 0.01));
      expect(caption.top, closeTo(182, 0.01));
    });

    testWidgets('is smaller when it is longer than eight characters', (
      tester,
    ) async {
      double size(String title) => tester
          .renderObject<RenderParagraph>(find.text(title))
          .text
          .style!
          .fontSize!;

      await pump(tester, [], title: 'Profiles');
      expect(size('Profiles'), 50);
      await pump(tester, [], title: 'The Spine');
      expect(size('The Spine'), 33);
      // Six letters, though the accents are stored separately here.
      await pump(tester, [], title: 'Re\u0301sume\u0301s!');
      expect(size('Re\u0301sume\u0301s!'), 50);
    });

    testWidgets('is never clipped, at any width or text size', (tester) async {
      final days = objects(planJson(), 'days');
      final titles = {for (final day in days) day['title'] as String};
      final most = days
          .map((day) => (day['targets'] as List).length)
          .reduce((a, b) => a > b ? a : b);
      final lamps = List.filled(most, true);

      for (final width in [320.0, 360.0, 412.0]) {
        for (final scale in [1.0, 1.3, 2.0]) {
          for (final title in titles) {
            final reason = '$title at $width, $scale times';
            await pump(
              tester,
              lamps,
              title: title,
              width: width,
              textScale: scale,
              prahar: Prahar.bhimpalasi,
            );
            expect(tester.takeException(), isNull, reason: reason);

            final paragraph = tester.renderObject<RenderParagraph>(
              find.text(title),
            );
            expect(
              paragraph.size.width,
              greaterThanOrEqualTo(
                paragraph.getMinIntrinsicWidth(double.infinity),
              ),
              reason: '$reason, no word is split',
            );

            final window = tester.getRect(find.byType(SkyWindow));
            final unit = window.width / 340;
            // The lamps' flames start at 318.35.
            final free = Rect.fromLTRB(
              window.left + 40 * unit,
              window.top + 110 * unit,
              window.right - 40 * unit,
              window.top + 318.4 * unit,
            );
            for (final text in [title, Prahar.bhimpalasi.caption]) {
              final rect = tester.getRect(find.text(text));
              expect(
                free.expandToInclude(rect),
                free,
                reason: '$reason: "$text" at $rect',
              );
            }
          }
        }
      }
    });

    testWidgets('is read once with its caption, and the drawing is not', (
      tester,
    ) async {
      await pump(tester, [true, false]);

      final labels = <String>[];
      void visit(SemanticsNode node) {
        if (node.label.isNotEmpty) labels.add(node.label);
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      visit(tester.getSemantics(find.byType(SkyWindow)));
      expect(labels, ['SyncKit\n${Prahar.bhairav.caption}']);
    });
  });
}

const _flame = Color(0xFFFFD36B);

/// Paints the window and returns the colour at a point of the 340 by 356
/// drawing.
Future<Color Function(double x, double y)> _paint(
  WidgetTester tester,
  Prahar prahar,
  List<double> flames,
) async {
  const scale = 4;
  const width = 340 * scale;
  const height = 356 * scale;
  final recorder = ui.PictureRecorder();
  SkyPainter(
    sky: Sky.of(prahar),
    flames: flames,
  ).paint(Canvas(recorder), Size(width.toDouble(), height.toDouble()));
  final data = await tester.runAsync(() async {
    final image = await recorder.endRecording().toImage(width, height);
    return await image.toByteData();
  });
  Color at(double x, double y) {
    final i = ((y * scale).round() * width + (x * scale).round()) * 4;
    return Color.fromARGB(
      data!.getUint8(i + 3),
      data.getUint8(i),
      data.getUint8(i + 1),
      data.getUint8(i + 2),
    );
  }

  return at;
}
