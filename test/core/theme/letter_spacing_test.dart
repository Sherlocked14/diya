import 'package:diya/core/theme/theme_context.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_diya.dart';

void main() {
  // Material spaces its letters out, which pulls joined Hindi and Urdu apart.
  testWidgets('no text has space added between its letters', (tester) async {
    await pumpDiya(
      tester,
      Builder(
        builder: (context) {
          final text = context.text;
          return Column(
            children: [
              const Text('plain'),
              for (final style in [
                text.hero,
                text.heroLong,
                text.title,
                text.section,
                text.body,
                text.target,
                text.small,
                text.verseHindi,
                text.verseHindiBelow,
                text.verseUrdu,
              ])
                Text('styled', style: style),
            ],
          );
        },
      ),
    );

    final spacings = [
      for (final line in tester.widgetList<RichText>(find.byType(RichText)))
        line.text.style!.letterSpacing ?? 0,
    ];

    expect(spacings, hasLength(11));
    expect(spacings, everyElement(0));
  });
}
