import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/theme/space.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/record/presentation/widgets/hours_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/contrast.dart';
import '../../../helpers/pump_diya.dart';

void main() {
  Future<void> pump(WidgetTester tester, Map<int, int> hours) =>
      pumpDiya(tester, HoursChart(hours: hours, totalDays: 23));

  /// The bar of every day, whether anything of it is drawn or not.
  List<Rect> bars(WidgetTester tester) => [
    for (var day = 1; day <= 23; day++)
      tester.getRect(find.byKey(ValueKey(day))),
  ];

  testWidgets('has a bar for each day, in order and of one width', (
    tester,
  ) async {
    await pump(tester, {4: 6, 5: 12});
    final all = bars(tester);
    for (var i = 1; i < all.length; i++) {
      expect(all[i].left - all[i - 1].right, moreOrLessEquals(Space.xs));
      expect(all[i].width, moreOrLessEquals(all[0].width));
      expect(all[i].bottom, all[0].bottom);
    }
    expect(all[3].height * 2, moreOrLessEquals(all[4].height));
    expect(find.text('Day 1'), findsOneWidget);
    expect(find.text('Day 23'), findsOneWidget);
  });

  testWidgets('a day of no hours differs from one that is not closed', (
    tester,
  ) async {
    await pump(tester, {4: 0, 5: 1});
    final all = bars(tester);
    expect(all[2].height, 0);
    expect(all[3].height, greaterThanOrEqualTo(2));
    expect(all[4].height, greaterThan(all[3].height));
  });

  testWidgets('sixteen hours stay inside the chart', (tester) async {
    await pump(tester, {1: 16, 2: 8});
    final all = bars(tester);
    final chart = tester.getRect(find.byType(HoursChart));
    expect(all[0].top, greaterThanOrEqualTo(chart.top));
    expect(all[1].height * 2, moreOrLessEquals(all[0].height));
  });

  testWidgets('twelve hours fill it, however little was done so far', (
    tester,
  ) async {
    await pump(tester, {1: 12});
    final full = bars(tester)[0].height;
    await pump(tester, {1: 3});
    expect(bars(tester)[0].height * 4, moreOrLessEquals(full));
    expect(isMoving(tester), isFalse);
  });

  for (final (hours, spoken) in [
    ({4: 9, 5: 0, 6: 12}, 'Hours of each closed day, from 0 to 12.'),
    ({4: 9, 5: 9}, 'Hours of each closed day, always 9.'),
    ({4: 9}, 'Hours of each closed day, always 9.'),
  ]) {
    testWidgets('a screen reader hears "$spoken" for $hours', (tester) async {
      await pump(tester, hours);
      expect(
        [
          for (final node in tester.semantics.simulatedAccessibilityTraversal())
            if (node.label.isNotEmpty) node.label,
        ],
        [spoken],
      );
    });
  }

  test('its bars stand out at every hour', () {
    for (final prahar in Prahar.values) {
      final DiyaColors(:clay, :wall) = DiyaColors.of(prahar);
      expect(contrast(clay, wall), greaterThanOrEqualTo(3), reason: '$prahar');
    }
  });
}
