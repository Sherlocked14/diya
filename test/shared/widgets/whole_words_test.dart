import 'package:diya/shared/widgets/whole_words.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fonts.dart';
import '../../helpers/pump_diya.dart';

// Every letter of the test font is a square.
void main() {
  RenderParagraph drawn(WidgetTester tester) =>
      tester.renderObject<RenderParagraph>(find.byType(RichText));

  Future<double> sizeOf(
    WidgetTester tester,
    String text, {
    double textScale = 1,
  }) async {
    await pumpDiya(
      tester,
      WholeWords(text, style: const TextStyle(fontSize: 20)),
      width: 200,
      textScale: textScale,
    );
    final paragraph = drawn(tester);
    expect(
      paragraph.getMinIntrinsicWidth(double.infinity),
      lessThanOrEqualTo(200.01),
    );
    return paragraph.textScaler.scale(paragraph.text.style!.fontSize!);
  }

  testWidgets('keeps its size when every word fits', (tester) async {
    expect(await sizeOf(tester, 'aaaaaaaaaa aaaaaaaaaa'), 20);
    expect(drawn(tester).size.height, greaterThan(20));
  });

  testWidgets('shrinks until its longest word is whole', (tester) async {
    expect(await sizeOf(tester, 'a ${'a' * 20}'), closeTo(10, 0.2));
  });

  testWidgets('measures at the size the reader chose', (tester) async {
    expect(await sizeOf(tester, 'a' * 8, textScale: 1.25), 25);
    expect(await sizeOf(tester, 'a' * 10, textScale: 2), closeTo(20, 0.2));
  });

  // The test font is no wider in bold. Kept last, because fonts stay loaded.
  group('in the real fonts', () {
    setUpAll(loadFonts);

    testWidgets('measures bold text when the phone uses bold', (tester) async {
      const word = 'Marketplace';
      const style = TextStyle(fontFamily: 'Mukta', fontSize: 40);
      double size() => drawn(tester).text.style!.fontSize!;
      double needed() => drawn(tester).getMinIntrinsicWidth(double.infinity);

      await pumpDiya(tester, const WholeWords(word, style: style));
      final width = needed().ceilToDouble();
      await pumpDiya(
        tester,
        const WholeWords(word, style: style),
        width: width,
      );
      expect(size(), 40);

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(boldText: true);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await pumpDiya(
        tester,
        const WholeWords(word, style: style),
        width: width,
      );
      expect(size(), lessThan(40));
      expect(needed(), lessThanOrEqualTo(width + 0.01));
    });

    testWidgets('a word that shrinks stays on one line', (tester) async {
      // Letters are rounded one by one, so a word does not shrink evenly.
      for (final word in ['everything?', 'Marketplace', 'Twenty-three']) {
        for (var width = 100.0; width < 200; width += 0.7) {
          await pumpDiya(
            tester,
            WholeWords(
              word,
              style: const TextStyle(fontFamily: 'RozhaOne', fontSize: 47),
            ),
            width: width,
          );
          final needed = drawn(tester).getMinIntrinsicWidth(double.infinity);
          expect(needed, lessThanOrEqualTo(width), reason: '$word in $width');
        }
      }
    });
  });
}
