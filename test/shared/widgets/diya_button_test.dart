import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:diya/shared/widgets/diya_link.dart';
import 'package:diya/shared/widgets/focus_ring.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_diya.dart';

void main() {
  final kinds = <String, Widget Function(VoidCallback? onPressed)>{
    'a button': (onPressed) => DiyaButton(label: 'Go', onPressed: onPressed),
    'a link': (onPressed) => Align(
      alignment: Alignment.topLeft,
      child: DiyaLink(label: 'Go', onPressed: onPressed),
    ),
  };

  for (final MapEntry(key: name, value: build) in kinds.entries) {
    group(name, () {
      testWidgets('is at least 48 high and answers all over', (tester) async {
        var taps = 0;
        await pumpDiya(tester, build(() => taps++));
        final target = find.byWidgetPredicate(
          (widget) => widget is DiyaButton || widget is DiyaLink,
        );

        final rect = tester.getRect(target);
        expect(rect.height, greaterThanOrEqualTo(48));
        expect(rect.width, greaterThanOrEqualTo(48));
        await tester.tapAt(rect.topLeft + const Offset(1, 1));
        await tester.tapAt(rect.bottomRight - const Offset(1, 1));
        expect(taps, 2);
        expect(isMoving(tester), isFalse);
      });

      testWidgets('is announced once, as a button', (tester) async {
        await pumpDiya(tester, build(() {}));
        expect(
          tester.getSemantics(find.text('Go')),
          matchesSemantics(
            label: 'Go',
            isButton: true,
            isFocusable: true,
            hasEnabledState: true,
            isEnabled: true,
            hasTapAction: true,
            hasFocusAction: true,
          ),
        );
      });

      testWidgets('does nothing when disabled', (tester) async {
        await pumpDiya(tester, build(null));
        await tester.tap(find.text('Go'));

        expect(
          tester.getSemantics(find.text('Go')),
          matchesSemantics(label: 'Go', isButton: true, hasEnabledState: true),
        );
        expect(
          tester.widget<Opacity>(find.byType(Opacity)).opacity,
          lessThan(1),
        );
      });

      testWidgets('works from a keyboard and shows where it is', (
        tester,
      ) async {
        var taps = 0;
        await pumpDiya(tester, build(() => taps++));
        FocusRing ring() => tester.widget(find.byType(FocusRing));
        expect(ring().isVisible, isFalse);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(ring().isVisible, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        expect(taps, 1);
      });

      testWidgets('keeps a long label whole at large text', (tester) async {
        const label = 'Begin The Foundation now and see the whole record';
        await pumpDiya(
          tester,
          name == 'a button'
              ? DiyaButton(label: label, onPressed: () {})
              : DiyaLink(label: label, onPressed: () {}),
          textScale: 1.3,
          width: 296,
        );
        expect(tester.takeException(), isNull);
        final text = tester.renderObject<RenderParagraph>(find.text(label));
        expect(text.didExceedMaxLines, isFalse);
        expect(text.size.width, lessThanOrEqualTo(296));
      });
    });
  }

  testWidgets('a button is gold and as wide as its place', (tester) async {
    await pumpDiya(tester, DiyaButton(label: 'Go', onPressed: () {}));
    final colors = DiyaColors.of(Prahar.bhairav);

    expect(tester.getSize(find.byType(DiyaButton)), const Size(360, 48));
    expect(
      find.byType(DiyaButton),
      paints..rrect(
        color: colors.gold,
        rrect: RRect.fromLTRBR(0, 0, 360, 48, const Radius.circular(10)),
      ),
    );
    final style = tester
        .renderObject<RenderParagraph>(find.text('Go'))
        .text
        .style!;
    expect(style.color, colors.onGold);
    expect(style.fontWeight, FontWeight.w500);
  });

  testWidgets('a link has a line under every line of text', (tester) async {
    await pumpDiya(
      tester,
      DiyaLink(label: 'aaaa aaaa', onPressed: () {}),
      width: 100,
    );
    final link = find.descendant(
      of: find.byType(DiyaLink),
      matching: find.byType(CustomPaint),
    );
    expect(link, paintsExactlyCountTimes(#drawLine, 2));

    await pumpDiya(
      tester,
      DiyaLink(
        label: 'aaaa',
        lineColor: const Color(0xFFF2B33D),
        onPressed: () {},
      ),
    );
    expect(link, paints..line(color: const Color(0xFFF2B33D), strokeWidth: 1));
  });

  testWidgets('the line stays just under the letters at any text size', (
    tester,
  ) async {
    for (final scale in [1.0, 1.3, 2.0]) {
      await pumpDiya(
        tester,
        DiyaLink(label: 'aaaa', onPressed: () {}),
        textScale: scale,
      );
      final text = tester.renderObject<RenderBox>(find.text('aaaa'));
      final baseline = text.getDryBaseline(
        text.constraints,
        TextBaseline.alphabetic,
      )!;
      expect(
        find.descendant(
          of: find.byType(DiyaLink),
          matching: find.byType(CustomPaint),
        ),
        paints..something((method, arguments) {
          if (method != #drawLine) return false;
          final from = arguments[0] as Offset;
          final to = arguments[1] as Offset;
          return from.dx.abs() < 0.5 &&
              (to.dx - text.size.width).abs() < 0.5 &&
              (from.dy - baseline - 4.5).abs() < 0.5 &&
              from.dy == to.dy;
        }),
        reason: '$scale times',
      );
    }
  });
}
