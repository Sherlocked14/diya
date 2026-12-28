import 'package:diya/shared/widgets/diya_field.dart';
import 'package:diya/shared/widgets/focus_ring.dart';
import 'package:diya/shared/widgets/rune_limit_formatter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_diya.dart';

TextEditingValue _value(String text, {TextRange composing = TextRange.empty}) =>
    TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
      composing: composing,
    );

void main() {
  late TextEditingController controller;
  setUp(() => controller = TextEditingController());
  tearDown(() => controller.dispose());

  Future<void> pump(
    WidgetTester tester, {
    int? maxLength,
    int lines = 1,
    double textScale = 1,
    bool reduceMotion = false,
  }) => pumpDiya(
    tester,
    Column(
      children: [
        DiyaField(
          label: 'Notes',
          hint: 'Anything worth keeping',
          controller: controller,
          maxLength: maxLength,
          lines: lines,
        ),
      ],
    ),
    textScale: textScale,
    reduceMotion: reduceMotion,
  );

  testWidgets('its label is read, and its hint is seen', (tester) async {
    await pump(tester);
    final data = tester
        .getSemantics(find.byType(EditableText))
        .getSemanticsData();

    expect(data.label, startsWith('Notes'));
    expect('${data.label} ${data.hint}', contains('Anything worth keeping'));
    expect(data.flagsCollection.isTextField, isTrue);
    expect(find.text('Notes'), findsNothing);
    expect(find.text('Anything worth keeping'), findsOneWidget);

    await tester.enterText(find.byType(EditableText), 'Hello');
    await tester.pump();
    final typed = tester
        .getSemantics(find.byType(EditableText))
        .getSemanticsData();
    expect((typed.label, typed.value), ('Notes', 'Hello'));
  });

  testWidgets('it is at least 48 high, or as high as its lines', (
    tester,
  ) async {
    await pump(tester);
    expect(tester.getSize(find.byType(DiyaField)), const Size(360, 48));

    final edge = tester.getRect(find.byType(DiyaField));
    await tester.tapAt(edge.topLeft + const Offset(2, 2));
    await tester.pump();
    expect(controller.selection.isValid, isTrue);

    await pump(tester, lines: 3);
    expect(tester.getSize(find.byType(DiyaField)).height, 3 * 24 + 20);
    await pump(tester, lines: 3, textScale: 1.3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('focus is shown at once, without a ticker', (tester) async {
    await pump(tester, reduceMotion: true);
    FocusRing ring() => tester.widget(find.byType(FocusRing));
    expect(ring().isVisible, isFalse);

    await tester.tap(find.byType(DiyaField));
    await tester.pump();
    await tester.pump();
    expect(ring().isVisible, isTrue);
    expect(isMoving(tester), isFalse);

    await tester.enterText(find.byType(EditableText), 'Hello');
    await tester.pump();
    expect(isMoving(tester), isFalse);
  });

  group('the limit', () {
    TextEditingValue type(
      int max,
      TextEditingValue old,
      TextEditingValue now,
    ) => RuneLimitFormatter(max).formatEditUpdate(old, now);

    test('counts code points, as the database does', () {
      // Two code points, though it looks like one letter.
      expect('कि'.runes, hasLength(2));
      expect(type(4, _value(''), _value('किकि')).text, 'किकि');
      expect(type(3, _value(''), _value('किकि')).text, 'कि');
      // One code point, though Dart stores it as two units.
      expect(type(2, _value(''), _value('𝄞𝄞')).text, '𝄞𝄞');
      expect(type(1, _value(''), _value('𝄞𝄞')).text, '𝄞');
    });

    test('never leaves part of a letter', () {
      expect(type(2, _value(''), _value('क्षि')).text, '');
      expect(type(5, _value(''), _value('अक्षिक्षि')).text, 'अक्षि');
    });

    test('keeps the end when something is added in the middle', () {
      const old = TextEditingValue(
        text: 'abef',
        selection: TextSelection.collapsed(offset: 2),
      );
      const now = TextEditingValue(
        text: 'abcdef',
        selection: TextSelection.collapsed(offset: 4),
      );

      expect(
        type(5, old, now),
        const TextEditingValue(
          text: 'abcef',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
    });

    test('a vowel sign that does not fit leaves its letter alone', () {
      expect(type(1, _value('क'), _value('कि')).text, 'क');
    });

    test('text still being composed is left alone, then cut', () {
      final composing = _value(
        'ab cdef',
        composing: const TextRange(start: 3, end: 7),
      );
      expect(type(5, _value('ab '), composing), composing);

      final result = type(5, composing, _value('ab cdef'));
      expect(result.text, 'ab cd');
      expect(result.selection, const TextSelection.collapsed(offset: 5));
    });

    test('composing in the middle never costs the end', () {
      const composing = TextEditingValue(
        text: 'ab cdef xy',
        selection: TextSelection.collapsed(offset: 7),
        composing: TextRange(start: 3, end: 7),
      );
      expect(
        type(8, composing, composing.copyWith(composing: TextRange.empty)).text,
        'ab cd xy',
      );
    });

    testWidgets('holds in the field, without a counter', (tester) async {
      await pump(tester, maxLength: 3);
      await tester.enterText(find.byType(EditableText), 'abcdef');
      await tester.pump();

      expect(controller.text, 'abc');
      expect(find.textContaining('/3'), findsNothing);
    });

    testWidgets('holds when the field is left while composing', (tester) async {
      await pump(tester, maxLength: 3);
      await tester.showKeyboard(find.byType(EditableText));
      tester.testTextInput.updateEditingValue(
        _value('abcdef', composing: const TextRange(start: 0, end: 6)),
      );
      await tester.pump();
      expect(controller.text, 'abcdef');

      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      expect(controller.text, 'abc');
    });

    testWidgets('no limit means no cutting', (tester) async {
      await pump(tester);
      await tester.enterText(find.byType(EditableText), 'a' * 500);
      expect(controller.text, hasLength(500));
    });
  });
}
