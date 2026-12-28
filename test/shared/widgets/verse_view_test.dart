import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/shared/widgets/verse_view.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/plan_days.dart';
import '../../helpers/pump_diya.dart';

// Every letter of the test font is a square, so a line of 36 letters at size 20
// is exactly 720 wide.
final List<String> _urdu = [
  List.filled(30, 'ا').join(),
  List.filled(36, 'ا').join(),
];

void main() {
  RenderParagraph drawn(WidgetTester tester, String text) =>
      tester.renderObject<RenderParagraph>(find.text(text));

  /// The style the letters are painted with.
  TextStyle style(WidgetTester tester, String text) =>
      drawn(tester, text).text.style!;

  Verse verse({List<String>? urdu, List<String> hindi = const ['क', 'ख']}) =>
      Verse(
        urdu: urdu ?? _urdu,
        hindi: hindi,
        meaning: 'Meaning.',
        poet: const Poet(name: 'Mir', years: '1723 to 1810', note: 'A note.'),
      );

  testWidgets('Urdu comes first, then Hindi, the meaning and the poet', (
    tester,
  ) async {
    await pumpDiya(tester, VerseView(verse: verse()));

    final order = [
      ..._urdu,
      'क',
      'ख',
      'Meaning.',
      'Mir',
      '1723 to 1810. A note.',
    ];
    expect(find.byType(Text), findsNWidgets(order.length));
    final tops = [
      for (final text in order) tester.getTopLeft(find.text(text)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(
      drawn(tester, 'Mir').text.style!.color,
      DiyaColors.of(Prahar.bhairav).gold,
    );
    expect(
      drawn(tester, '1723 to 1810. A note.').text.style!.color,
      DiyaColors.of(Prahar.bhairav).soft,
    );
    expect(
      drawn(tester, 'Meaning.').text.style!.color,
      DiyaColors.of(Prahar.bhairav).cream,
    );
  });

  testWidgets('Urdu reads right to left and Hindi left to right', (
    tester,
  ) async {
    await pumpDiya(tester, VerseView(verse: verse()));

    expect(drawn(tester, _urdu.first).textDirection, TextDirection.rtl);
    expect(drawn(tester, 'क').textDirection, TextDirection.ltr);
    expect(
      tester.getTopRight(find.text(_urdu.first)).dx,
      360,
      reason: 'Urdu begins at the right edge',
    );
    expect(tester.getTopLeft(find.text('क')).dx, 0);
  });

  testWidgets('a screen reader is told which language each line is in', (
    tester,
  ) async {
    await pumpDiya(tester, VerseView(verse: verse()));

    Locale? spoken(String text) => tester
        .getSemantics(find.text(text))
        .getSemanticsData()
        .attributedLabel
        .attributes
        .whereType<LocaleStringAttribute>()
        .firstOrNull
        ?.locale;
    expect(spoken(_urdu.first), const Locale('ur'));
    expect(spoken('क'), const Locale('hi'));
    expect(spoken('Meaning.'), isNull);
  });

  testWidgets('Hindi is large alone and smaller under Urdu', (tester) async {
    await pumpDiya(tester, VerseView(verse: verse()));
    expect(style(tester, 'क').fontFamily, 'Mukta');
    expect(style(tester, 'क').fontSize, 18);

    await pumpDiya(tester, VerseView(verse: verse(urdu: [])));
    expect(find.text(_urdu.first), findsNothing);
    expect(style(tester, 'क').fontFamily, 'RozhaOne');
    expect(style(tester, 'क').fontSize, 25);
    expect(tester.getTopLeft(find.text('क')).dy, 0);
  });

  group('Urdu', () {
    Future<void> check(
      WidgetTester tester, {
      required double width,
      required double size,
      required bool isWhole,
      double textScale = 1,
      double letterSpacing = 0,
      List<String>? lines,
    }) async {
      final reason = '$width wide at $textScale times';
      await pumpDiya(
        tester,
        DefaultTextStyle.merge(
          style: TextStyle(letterSpacing: letterSpacing),
          child: VerseView(verse: verse(urdu: lines)),
        ),
        width: width,
        textScale: textScale,
      );
      expect(tester.takeException(), isNull, reason: reason);
      for (final line in lines ?? _urdu) {
        expect(style(tester, line).fontSize, size, reason: reason);
      }
      final lineHeight = size * textScale * 2.35;
      expect(
        drawn(tester, (lines ?? _urdu).last).size.height,
        isWhole
            ? closeTo(lineHeight, 1)
            : greaterThanOrEqualTo(lineHeight * 2 - 1),
        reason: reason,
      );
    }

    testWidgets('stays large when there is room', (tester) async {
      await check(tester, width: 900, size: 25, isWhole: true);
    });

    testWidgets('shrinks until its longest line is whole', (tester) async {
      await check(tester, width: 899, size: 24, isWhole: true);
      await check(tester, width: 720, size: 20, isWhole: true);
      await check(tester, width: 612, size: 17, isWhole: true);
    });

    testWidgets('wraps at a readable size when it cannot fit', (tester) async {
      await check(tester, width: 611, size: 21, isWhole: false);
      await check(tester, width: 296, size: 21, isWhole: false);
    });

    testWidgets('measures at the size the reader chose', (tester) async {
      await check(tester, width: 1000, size: 21, isWhole: true, textScale: 1.3);
      await check(tester, width: 720, size: 21, isWhole: false, textScale: 1.3);
    });

    testWidgets('measures with the style it is drawn in', (tester) async {
      await check(
        tester,
        width: 1008,
        size: 23,
        isWhole: true,
        letterSpacing: 5,
        // Joined scripts ignore letter spacing, so this line is not in Urdu.
        lines: ['a' * 36],
      );
    });
  });

  testWidgets('every verse in the plan fits a small phone', (tester) async {
    for (var day = 1; day <= 23; day++) {
      for (final scale in [1.0, 1.3]) {
        await pumpDiya(
          tester,
          SingleChildScrollView(child: VerseView(verse: planDay(day).verse)),
          width: 296,
          textScale: scale,
        );
        expect(tester.takeException(), isNull, reason: 'day $day');
      }
    }
  });
}
