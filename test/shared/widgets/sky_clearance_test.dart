import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/shared/widgets/hills.dart';
import 'package:diya/shared/widgets/sky.dart';
import 'package:diya/shared/widgets/sky_painter.dart';
import 'package:diya/shared/widgets/sky_window.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/contrast.dart';
import '../../helpers/plan_json.dart';
import '../../helpers/pump_diya.dart';

void main() {
  setUpAll(() async {
    for (final (family, file) in [
      ('RozhaOne', 'RozhaOne-Regular'),
      ('Mukta', 'Mukta-Regular'),
    ]) {
      final bytes = File('assets/fonts/$file.ttf').readAsBytesSync();
      await (FontLoader(
        family,
      )..addFont(Future.syncValue(ByteData.sublistView(bytes)))).load();
    }
  });

  final inks = <(String, double), Rect>{};

  /// Where the letters of [text] are painted, in the drawing's own units.
  Future<Rect> painted(WidgetTester tester, String text) async {
    final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
    final ink = inks[(text, paragraph.size.height)] ??= (await tester.runAsync(
      () => _ink(paragraph),
    ))!;
    final window = tester.renderObject<RenderBox>(find.byType(SkyWindow));
    final rect = MatrixUtils.transformRect(
      paragraph.getTransformTo(window),
      ink,
    );
    final unit = window.size.width / SkyPainter.drawing.width;
    return Rect.fromLTRB(
      rect.left / unit,
      rect.top / unit,
      rect.right / unit,
      rect.bottom / unit,
    );
  }

  final titles = [
    for (final day in objects(planJson(), 'days')) day['title'] as String,
  ];

  for (final width in [320.0, 360.0, 411.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('the words are clear of the view, $width wide at $scale '
          'times text', (tester) async {
        final titleInks = <String, Rect>{};
        for (final prahar in Prahar.values) {
          final sky = Sky.of(prahar);
          for (final title in titles) {
            await pumpDiya(
              tester,
              // A new key shows each hour at once instead of fading to it.
              SkyWindow(
                key: ValueKey(prahar),
                prahar: prahar,
                title: title,
                lamps: const [],
              ),
              width: width,
              textScale: scale,
            );
            final words = await painted(tester, title);
            final caption = await painted(tester, prahar.caption);
            titleInks[title] = words;

            for (final (name, ink) in [
              (title, words),
              (prahar.caption, caption),
            ]) {
              final reason = '${prahar.name}: "$name" at $ink';
              expect(_gapToSun(ink, sky.sunAt), greaterThan(2), reason: reason);
              // Clear of the gold line too, with room to spare.
              for (final point in _edge(ink.inflate(5))) {
                expect(SkyPainter.arch.contains(point), isTrue, reason: reason);
                expect(
                  Hills.shapes.first.contains(point),
                  isFalse,
                  reason: reason,
                );
              }
            }
            expect(words.bottom, lessThan(caption.top), reason: title);

            final colors = DiyaColors.of(prahar);
            for (final y in [caption.top, caption.bottom]) {
              final behind = Color.lerp(
                colors.skyTop,
                colors.skyBottom,
                y / SkyPainter.drawing.height,
              )!;
              expect(
                contrast(colors.ink, behind),
                greaterThanOrEqualTo(4.5),
                reason: '${prahar.name}, the caption under "$title"',
              );
            }
          }
        }
      });
    }
  }
}

/// The smallest box around the painted pixels of [paragraph].
Future<Rect> _ink(RenderParagraph paragraph) async {
  const room = 20;
  const scale = 2;
  final painter = TextPainter(
    text: paragraph.text,
    textDirection: paragraph.textDirection,
    textScaler: paragraph.textScaler,
  )..layout();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(scale.toDouble());
  painter.paint(canvas, Offset(room.toDouble(), room.toDouble()));
  final width = (painter.width.ceil() + room * 2) * scale;
  final height = (painter.height.ceil() + room * 2) * scale;
  painter.dispose();
  final image = await recorder.endRecording().toImage(width, height);
  final data = (await image.toByteData())!;
  var (left, top, right, bottom) = (width, height, 0, 0);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      if (data.getUint8((y * width + x) * 4 + 3) < 32) continue;
      left = min(left, x);
      right = max(right, x + 1);
      top = min(top, y);
      bottom = max(bottom, y + 1);
    }
  }
  return Rect.fromLTRB(
    left / scale - room,
    top / scale - room,
    right / scale - room,
    bottom / scale - room,
  );
}

double _gapToSun(Rect ink, Offset sun) {
  final nearest = Offset(
    sun.dx.clamp(ink.left, ink.right),
    sun.dy.clamp(ink.top, ink.bottom),
  );
  return (nearest - sun).distance - SkyPainter.sunRadius;
}

/// Points all along the edge of [rect], at most one unit apart.
Iterable<Offset> _edge(Rect rect) sync* {
  for (var x = rect.left; x < rect.right; x++) {
    yield Offset(x, rect.top);
    yield Offset(x, rect.bottom);
  }
  for (var y = rect.top; y < rect.bottom; y++) {
    yield Offset(rect.left, y);
    yield Offset(rect.right, y);
  }
  yield rect.bottomRight;
}
