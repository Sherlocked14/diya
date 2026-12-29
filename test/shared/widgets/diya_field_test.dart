import 'dart:math';

import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/shared/widgets/diya_field.dart';
import 'package:diya/shared/widgets/focus_ring.dart';
import 'package:diya/shared/widgets/rune_limit_formatter.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/contrast.dart';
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
    bool isOneLine = false,
    double textScale = 1,
    bool reduceMotion = false,
    Prahar prahar = Prahar.bhairav,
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
          isOneLine: isOneLine,
        ),
      ],
    ),
    textScale: textScale,
    reduceMotion: reduceMotion,
    prahar: prahar,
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

  testWidgets('one line of text turns line breaks into spaces', (tester) async {
    await pump(tester, isOneLine: true, lines: 3, maxLength: 10);
    await tester.showKeyboard(find.byType(EditableText));
    for (final (typed, kept) in [
      ('a\nb', 'a b'),
      ('a\r\nb\rc\u2028d', 'a b c d'),
      ('एक\nदो', 'एक दो'),
      ('12345678\n90', '12345678 9'),
    ]) {
      controller.clear();
      tester.testTextInput.updateEditingValue(_value(typed));
      await tester.pump();
      expect(controller.text, kept);
      expect(controller.selection.extentOffset, kept.length);
    }

    final configuration = tester.testTextInput.setClientArgs!;
    expect(configuration['inputAction'], 'TextInputAction.done');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('more lines of text keep their line breaks', (tester) async {
    await pump(tester, lines: 3);
    await tester.enterText(find.byType(EditableText), 'a\nb');
    expect(controller.text, 'a\nb');
  });

  testWidgets('its hint can be read at every hour', (tester) async {
    for (final prahar in Prahar.values) {
      await pump(tester, prahar: prahar);
      await tester.pump();
      final hint = tester
          .renderObject<RenderParagraph>(find.text('Anything worth keeping'))
          .text
          .style!
          .color!;
      expect(
        contrast(hint, DiyaColors.of(prahar).field),
        greaterThanOrEqualTo(4.5),
        reason: prahar.name,
      );
    }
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

    /// A field's text through several edits, as the keyboard sends them.
    TextEditingValue typeAll(int max, List<TextEditingValue> edits) {
      final formatter = RuneLimitFormatter(max);
      return edits.reduce(formatter.formatEditUpdate);
    }

    /// [text] with the cursor at the `|`, composing the part in `[` and `]`.
    TextEditingValue at(String marked) {
      final plain = marked.replaceAll(RegExp(r'[\[\]|]'), '');
      int find(String mark) => marked
          .substring(0, marked.indexOf(mark))
          .replaceAll(RegExp(r'[\[\]|]'), '')
          .length;
      return TextEditingValue(
        text: plain,
        selection: TextSelection.collapsed(offset: find('|')),
        composing: marked.contains('[')
            ? TextRange(start: find('['), end: find(']'))
            : TextRange.empty,
      );
    }

    test('text still being composed is left alone, then cut', () {
      final composing = at('ab [cdef|]');
      expect(typeAll(5, [at('ab |'), composing]), composing);
      expect(
        typeAll(5, [at('ab |'), at('ab [cd|]'), composing, at('ab cdef|')]),
        at('ab cd|'),
      );
    });

    test('a full field refuses what is typed before its words', () {
      expect(
        typeAll(9, [at('|hello end'), at('[x|hello] end'), at('x|hello end')]),
        at('|hello end'),
      );
    });

    test('a full field refuses a letter that would replace another', () {
      expect(typeAll(3, [at('क|'), at('क्षि|')]), at('क|'));
      expect(typeAll(3, [at('कख|'), at('[किखा|]'), at('किखा|')]), at('कख|'));
      expect(typeAll(4, [at('helo|'), at('hello|')]), at('helo|'));
    });

    test('pasting over a selection keeps what fits', () {
      final selected = at('one two|').copyWith(
        selection: const TextSelection(baseOffset: 4, extentOffset: 7),
      );
      expect(typeAll(8, [selected, at('one abcdef|')]), at('one abcd|'));
    });

    test('the cursor stays where it was when a letter is refused', () {
      expect(typeAll(4, [at('bo|ok'), at('boo|ok')]), at('bo|ok'));
      expect(
        typeAll(4, [at('bo|ok'), at('[boo|ok]'), at('boo|ok')]),
        at('bo|ok'),
      );
    });

    test('the cursor stays where it was moved to', () {
      expect(
        typeAll(9, [at('|hello end'), at('[x|hello] end'), at('xhello e|nd')]),
        at('hello e|nd'),
      );
      expect(
        typeAll(5, [at('ab [cd|]'), at('ab [cdef|]'), at('a|b cdef')]),
        at('a|b cd'),
      );
    });

    test('text replaced from outside is the new starting point', () {
      final formatter = RuneLimitFormatter(5);
      final over = at('[abcdefg|]');
      expect(formatter.formatEditUpdate(at('abcd|'), over), over);

      expect(
        formatter.formatEditUpdate(at('xyz|'), at('xyzuvw|')),
        at('xyzuv|'),
      );

      formatter.formatEditUpdate(at('abcd|'), over);
      expect(
        formatter.formatEditUpdate(at('zyxwvuts|'), at('zyxwvut|')),
        at('zyxwv|'),
      );
    });

    test('no order of edits passes the limit or loses words', () {
      final random = Random(5);
      const letters = ['a', 'b', ' ', 'क', 'ि', 'क्षि', '्', '𝄞', 'é'];
      for (var round = 0; round < 300; round++) {
        final max = 1 + random.nextInt(8);
        final formatter = RuneLimitFormatter(max);
        var value = at('|');
        var kept = '';
        for (var i = 0; i < 12; i++) {
          final places = [
            0,
            for (final (n, _) in value.text.characters.indexed)
              value.text.characters.take(n + 1).string.length,
          ];
          final place = places[random.nextInt(places.length)];
          final added = letters[random.nextInt(letters.length)];
          final text = value.text.replaceRange(place, place, added);
          final end = place + added.length;
          final typed = TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: end),
            composing: random.nextBool()
                ? TextRange(start: place, end: end)
                : TextRange.empty,
          );
          value = formatter.formatEditUpdate(value, typed);
          if (!value.composing.isValid) {
            expect(value.text.runes.length, lessThanOrEqualTo(max));
            expect(value.selection.end, lessThanOrEqualTo(value.text.length));
            // Only additions were made, so everything kept is still in order.
            final now = value.text.runes.toList();
            var from = 0;
            for (final rune in kept.runes) {
              from = now.indexOf(rune, from) + 1;
              expect(from, isPositive, reason: '"$kept" to "${value.text}"');
            }
            kept = value.text;
          }
        }
      }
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

    testWidgets('refuses new words in the field itself', (tester) async {
      controller.text = 'hello end';
      await pump(tester, maxLength: 9);
      await tester.showKeyboard(find.byType(EditableText));
      tester.testTextInput.updateEditingValue(at('[x|hello] end'));
      await tester.pump();
      expect(controller.text, 'xhello end');

      // The field may be rebuilt before the word is finished.
      await pump(tester, maxLength: 9);
      tester.testTextInput.updateEditingValue(at('x|hello end'));
      expect(controller.value, at('|hello end'));
    });

    testWidgets('no limit means no cutting', (tester) async {
      await pump(tester);
      await tester.enterText(find.byType(EditableText), 'a' * 500);
      expect(controller.text, hasLength(500));
    });
  });
}
