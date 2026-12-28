import 'package:diya/core/time/prahar.dart';
import 'package:diya/shared/widgets/lamp.dart';
import 'package:diya/shared/widgets/sky_window.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_diya.dart';

void main() {
  testWidgets('no flame animation when motion is reduced', (tester) async {
    for (final isLit in [false, true]) {
      await pumpDiya(
        tester,
        Column(
          children: [
            Lamp(isLit: isLit),
            SkyWindow(prahar: Prahar.todi, title: 'Vault', lamps: [isLit]),
          ],
        ),
        reduceMotion: true,
      );
      expect(isMoving(tester), isFalse);
    }
  });

  testWidgets('a lamp keeps the size of the drawing', (tester) async {
    await pumpDiya(tester, const Center(child: Lamp(isLit: true)));

    expect(tester.getSize(find.byType(Lamp)), const Size(16, 21));
  });

  testWidgets('only a lit lamp has a flame and a filled bowl', (tester) async {
    await pumpDiya(tester, const Center(child: Lamp(isLit: false)));
    final lamp = find.descendant(
      of: find.byType(Lamp),
      matching: find.byType(CustomPaint),
    );
    expect(lamp, isNot(paints..path(style: PaintingStyle.fill)));

    await pumpDiya(tester, const Center(child: Lamp(isLit: true)));
    expect(
      lamp,
      paints
        ..path(color: const Color(0xFFF2B33D), style: PaintingStyle.fill)
        ..path(color: const Color(0xFFD9793A), style: PaintingStyle.fill)
        ..path(color: const Color(0xFFF2B33D), style: PaintingStyle.stroke),
    );
  });

  testWidgets('a lamp says nothing to a screen reader', (tester) async {
    await pumpDiya(
      tester,
      Semantics(container: true, label: 'Read', child: const Lamp(isLit: true)),
    );

    expect(
      tester.getSemantics(find.byType(Lamp)),
      matchesSemantics(label: 'Read'),
    );
    expect(
      find.descendant(
        of: find.byType(Lamp),
        matching: find.byType(ExcludeSemantics),
      ),
      findsOneWidget,
    );
  });
}
