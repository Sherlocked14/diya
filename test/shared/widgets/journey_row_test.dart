import 'dart:typed_data';

import 'package:diya/shared/widgets/journey_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_diya.dart';

/// A canvas keeps widths in single precision.
double _painted(double width) => Float32List.fromList([width]).single;

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required int position,
    required bool positionClosed,
    int total = 23,
    double width = 312,
  }) => pumpDiya(
    tester,
    JourneyRow(
      position: position,
      total: total,
      positionClosed: positionClosed,
    ),
    width: width,
  );

  testWidgets('it says how many days are closed', (tester) async {
    await pump(tester, position: 8, positionClosed: false);
    expect(find.bySemanticsLabel('7 of 23 days closed'), findsOneWidget);

    await pump(tester, position: 8, positionClosed: true);
    expect(find.bySemanticsLabel('8 of 23 days closed'), findsOneWidget);
  });

  final row = find.descendant(
    of: find.byType(JourneyRow),
    matching: find.byType(CustomPaint),
  );

  testWidgets('closed days are filled and the current one is larger', (
    tester,
  ) async {
    const fill = PaintingStyle.fill;
    const stroke = PaintingStyle.stroke;

    await pump(tester, position: 2, total: 3, positionClosed: false);
    expect(
      row,
      paints
        ..circle(radius: 3, style: fill)
        ..circle(radius: 3, style: stroke, strokeWidth: _painted(0.8))
        ..circle(radius: 4.6, style: stroke, strokeWidth: _painted(1.6))
        ..circle(radius: 3, style: stroke),
    );
    expect(row, paintsExactlyCountTimes(#drawCircle, 4));

    await pump(tester, position: 2, total: 3, positionClosed: true);
    expect(
      row,
      paints
        ..circle(radius: 3, style: fill)
        ..circle(radius: 3, style: stroke)
        ..circle(radius: 4.6, style: fill)
        ..circle(radius: 4.6, style: stroke),
    );
  });

  testWidgets('the days are spread as in the design', (tester) async {
    await pump(tester, position: 1, positionClosed: false);
    expect(tester.getSize(find.byType(JourneyRow)), const Size(312, 12));
    expect(
      row,
      paints
        ..circle(x: 5, y: 6)
        ..circle(x: 18.7, y: 6),
    );
  });

  testWidgets('it fits narrow and wide rows, and a journey of one day', (
    tester,
  ) async {
    for (final width in [120.0, 292.0, 344.0]) {
      await pump(tester, position: 23, positionClosed: true, width: width);
      expect(tester.takeException(), isNull);
      expect(
        row,
        paints..something((method, arguments) {
          if (method != #drawCircle) return false;
          final center = arguments[0] as Offset;
          final radius = arguments[1] as double;
          return radius > 3.1 * (width / 312).clamp(0, 1) &&
              center.dx + radius <= width;
        }),
      );
    }
    await pump(tester, position: 1, total: 1, positionClosed: false);
    expect(tester.takeException(), isNull);
  });
}
