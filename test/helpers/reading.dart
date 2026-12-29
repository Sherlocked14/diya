import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Checks that no text on the page is cut, and that its end can be reached.
/// Words in a text that contains [unbroken] may run over two lines.
Future<void> expectReadable(
  WidgetTester tester,
  Size size, {
  String? reason,
  String? unbroken,
}) async {
  expect(tester.takeException(), isNull, reason: reason);
  final texts = find.byType(Text);
  for (final element in texts.evaluate()) {
    // The paragraph is what a Text draws itself with. One with a label of its
    // own for screen readers keeps it further down.
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.byElementPredicate((other) => other == element),
        matching: find.byType(RichText),
      ),
    );
    final why = '$reason: ${(element.widget as Text).data}';
    final left = paragraph.localToGlobal(Offset.zero).dx;
    expect(left, greaterThanOrEqualTo(0), reason: why);
    expect(
      left + paragraph.size.width,
      lessThanOrEqualTo(size.width),
      reason: why,
    );
    expect(paragraph.didExceedMaxLines, isFalse, reason: why);
    if (unbroken != null && paragraph.text.toPlainText().contains(unbroken)) {
      continue;
    }
    // A narrower box than the longest word would cut it in two.
    expect(
      paragraph.getMinIntrinsicWidth(double.infinity),
      lessThanOrEqualTo(paragraph.size.width + 0.01),
      reason: why,
    );
  }
  await tester.ensureVisible(texts.last);
  await tester.pump();
  final end = tester.getRect(texts.last).bottom;
  expect(end, lessThanOrEqualTo(size.height + 0.01), reason: reason);
}

/// The screens and text sizes that every page has to fit.
final List<(Size, double)> screens = [
  for (final width in [320.0, 360.0, 380.0, 411.0])
    for (final scale in [1.0, 1.3, 2.0]) (Size(width, 640), scale),
  for (final scale in [1.0, 1.3, 2.0]) (const Size(640, 360), scale),
];
