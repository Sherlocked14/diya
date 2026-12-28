import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/theme/diya_text.dart';
import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/contrast.dart';
import '../../helpers/pump_diya.dart';

void main() {
  test('contrast follows the WCAG formula', () {
    const black = Color(0xFF000000);
    const white = Color(0xFFFFFFFF);
    expect(contrast(black, white), closeTo(21, 0.001));
    expect(contrast(white, black), closeTo(21, 0.001));
    expect(contrast(white, white), 1);
    expect(contrast(const Color(0xFF777777), white), closeTo(4.48, 0.01));
  });

  group('colours', () {
    test('every prahar has readable text', () {
      for (final p in Prahar.values) {
        final c = DiyaColors.of(p);
        expect(
          contrast(c.cream, c.wall),
          greaterThanOrEqualTo(4.5),
          reason: p.name,
        );
        expect(
          contrast(c.soft, c.wall),
          greaterThanOrEqualTo(4.5),
          reason: p.name,
        );
        expect(
          contrast(c.gold, c.wall),
          greaterThanOrEqualTo(4.5),
          reason: p.name,
        );
        expect(
          contrast(c.ink, c.skyTop),
          greaterThanOrEqualTo(3),
          reason: p.name,
        );
        expect(
          contrast(c.onGold, c.gold),
          greaterThanOrEqualTo(4.5),
          reason: p.name,
        );
      }
    });

    test('each prahar has its own wall, sky and hills', () {
      expect({for (final p in Prahar.values) DiyaColors.of(p)}, hasLength(8));

      final dawn = DiyaColors.of(Prahar.bhairav);
      expect(dawn.wall, const Color(0xFF5B1F3A));
      expect(dawn.ink, const Color(0xFF4A1730));
      expect(dawn.skyTop, const Color(0xFFE9B7A0));
      expect(dawn.skyBottom, const Color(0xFFF6DFB4));
      expect(dawn.sun, const Color(0xFFD8472F));
      expect(dawn.hills, const [
        Color(0xFFB9808A),
        Color(0xFF8A4F68),
        Color(0xFF5A2C4B),
      ]);
    });

    test('the tints are opaque cream over the wall', () {
      for (final p in Prahar.values) {
        final c = DiyaColors.of(p);
        for (final (tint, share) in [
          (c.soft, 0.76),
          (c.line, 0.22),
          (c.field, 0.10),
        ]) {
          expect(tint.a, 1, reason: p.name);
          final red = c.cream.r * share + c.wall.r * (1 - share);
          expect(tint.r, closeTo(red, 0.003), reason: p.name);
        }
      }
    });

    test('fading starts and ends on exactly the two hours', () {
      final from = DiyaColors.of(Prahar.lalit);
      final to = DiyaColors.of(Prahar.bhairav);

      expect(from.lerp(to, 0), from);
      expect(from.lerp(to, 1), to);
      expect(from.lerp(null, 0.5), from);
    });

    test('halfway through a fade every colour is halfway', () {
      final from = DiyaColors.of(Prahar.lalit);
      final to = DiyaColors.of(Prahar.bhairav);
      final middle = from.lerp(to, 0.5);

      List<Color> all(DiyaColors c) => [
        c.wall,
        c.ink,
        c.cream,
        c.soft,
        c.gold,
        c.onGold,
        c.clay,
        c.line,
        c.field,
        c.skyTop,
        c.skyBottom,
        c.sun,
        ...c.hills,
      ];
      expect(all(middle), [
        for (final (i, color) in all(from).indexed)
          Color.lerp(color, all(to)[i], 0.5),
      ]);
    });

    test('a copy changes only what it is given', () {
      const other = Color(0xFF123456);
      final c = DiyaColors.of(Prahar.todi);

      expect(c.copyWith(), c);
      expect(c.copyWith(wall: other).wall, other);
      expect(c.copyWith(wall: other).copyWith(wall: c.wall), c);
    });
  });

  group('text', () {
    test('sizes, heights and fonts match the design', () {
      const t = DiyaText.standard;
      void check(TextStyle style, String family, double size, double height) {
        expect(
          (style.fontFamily, style.fontSize, style.height, style.fontWeight),
          (family, size, height, FontWeight.w400),
        );
      }

      check(t.hero, 'RozhaOne', 50, 1);
      check(t.heroLong, 'RozhaOne', 33, 1.1);
      check(t.title, 'RozhaOne', 34, 1.12);
      check(t.section, 'RozhaOne', 21, 1.2);
      check(t.body, 'Mukta', 16, 1.5);
      check(t.small, 'Mukta', 15, 1.5);
      check(t.verseHindi, 'RozhaOne', 25, 1.5);
      check(t.verseHindiBelow, 'Mukta', 18, 1.6);
      check(t.verseUrdu, 'NotoNastaliqUrdu', 25, 2.35);
      expect(t.section.color, DiyaColors.of(Prahar.sarang).gold);
    });

    test('fading starts and ends on exactly the two styles', () {
      const from = DiyaText.standard;
      final to = from.copyWith(
        hero: from.hero.copyWith(fontSize: 60),
        verseUrdu: from.verseUrdu.copyWith(fontSize: 35),
      );

      expect(from.lerp(to, 0), from);
      expect(from.lerp(to, 1), to);
      expect(from.lerp(to, 0.5).hero.fontSize, 55);
      expect(from.lerp(to, 0.5).verseUrdu.fontSize, 30);
      expect(from.lerp(to, 0.5).body, from.body);
      expect(from.lerp(null, 0.5), from);
      expect(from.copyWith(), from);
    });
  });

  test('spaces grow in fixed steps', () {
    expect([Space.xs, Space.s, Space.m, Space.l, Space.xl], [4, 8, 16, 24, 32]);
  });

  group('the theme', () {
    test('the colour scheme agrees with the hour', () {
      for (final p in Prahar.values) {
        final theme = AppTheme.of(p);
        final c = DiyaColors.of(p);

        expect(theme.extension<DiyaColors>(), c);
        expect(theme.extension<DiyaText>(), DiyaText.standard);
        expect(theme.scaffoldBackgroundColor, c.wall);
        expect(theme.brightness, Brightness.dark);
        expect(theme.colorScheme.brightness, Brightness.dark);
        expect(theme.colorScheme.surface, c.wall);
        expect(theme.colorScheme.onSurface, c.cream);
        expect(theme.colorScheme.primary, c.gold);
        expect(theme.colorScheme.onPrimary, c.onGold);
        expect(theme.textSelectionTheme.cursorColor, c.gold);
        expect(theme.splashFactory, NoSplash.splashFactory);
      }
    });

    testWidgets('screens read colours and text from the context', (
      tester,
    ) async {
      late BuildContext context;
      await pumpDiya(
        tester,
        prahar: Prahar.yaman,
        Builder(
          builder: (inner) {
            context = inner;
            return const Text('plain');
          },
        ),
      );

      expect(context.colors, DiyaColors.of(Prahar.yaman));
      expect(context.text, DiyaText.standard);
      final style = tester
          .renderObject<RenderParagraph>(find.text('plain'))
          .text
          .style!;
      expect(style.color, context.colors.cream);
      expect(style.fontFamily, 'Mukta');
      expect(style.fontSize, 16);
      expect(style.height, 1.5);
    });

    testWidgets('the whole theme fades between hours', (tester) async {
      final from = AppTheme.of(Prahar.malkauns);
      final to = AppTheme.of(Prahar.sarang);
      final middle = ThemeData.lerp(from, to, 0.5);

      expect(
        middle.extension<DiyaColors>(),
        DiyaColors.of(Prahar.malkauns).lerp(DiyaColors.of(Prahar.sarang), 0.5),
      );
      expect(
        middle.scaffoldBackgroundColor,
        middle.extension<DiyaColors>()!.wall,
      );
    });
  });
}
