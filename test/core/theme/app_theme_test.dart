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

    test('each prahar has the colours of the design', () {
      // Three differ a little from the first design, so the raga can be read:
      // Lalit's lower sky, and Yaman's ink and lower sky.
      // Wall, ink, sky from top to bottom, sun, then hills from the farthest.
      const design = {
        Prahar.malkauns: [
          Color(0xFF0A1228),
          Color(0xFFF3ECD4),
          Color(0xFF0F1B3F),
          Color(0xFF2F4A7C),
          Color(0xFFF3ECD4),
          Color(0xFF22365F),
          Color(0xFF172748),
          Color(0xFF0D1830),
        ],
        Prahar.lalit: [
          Color(0xFF1D1935),
          Color(0xFFF6E9E4),
          Color(0xFF2A2F5E),
          Color(0xFFB6879A),
          Color(0xFFF3ECD4),
          Color(0xFF5B4F7D),
          Color(0xFF40375F),
          Color(0xFF292342),
        ],
        Prahar.bhairav: [
          Color(0xFF5B1F3A),
          Color(0xFF4A1730),
          Color(0xFFE9B7A0),
          Color(0xFFF6DFB4),
          Color(0xFFD8472F),
          Color(0xFFB9808A),
          Color(0xFF8A4F68),
          Color(0xFF5A2C4B),
        ],
        Prahar.todi: [
          Color(0xFF243F3F),
          Color(0xFF17312F),
          Color(0xFFA9CBD0),
          Color(0xFFF7E8C4),
          Color(0xFFE8762F),
          Color(0xFFA9A884),
          Color(0xFF7B875F),
          Color(0xFF4C6148),
        ],
        Prahar.sarang: [
          Color(0xFF1F4A3A),
          Color(0xFF15382C),
          Color(0xFF7FC0C2),
          Color(0xFFF3E6B8),
          Color(0xFFF2B33D),
          Color(0xFF8FAE6B),
          Color(0xFF5F8A52),
          Color(0xFF37603F),
        ],
        Prahar.bhimpalasi: [
          Color(0xFF4A2914),
          Color(0xFF472510),
          Color(0xFFE7C98D),
          Color(0xFFF5DFA6),
          Color(0xFFD9612B),
          Color(0xFFC08A4D),
          Color(0xFF94602F),
          Color(0xFF633A20),
        ],
        Prahar.yaman: [
          Color(0xFF3A1430),
          Color(0xFFFFF6E2),
          Color(0xFF5C2F63),
          Color(0xFFE28142),
          Color(0xFFF8CF5C),
          Color(0xFFA2434F),
          Color(0xFF6F2947),
          Color(0xFF431A38),
        ],
        Prahar.bihag: [
          Color(0xFF151231),
          Color(0xFFF6ECD9),
          Color(0xFF1B1F4A),
          Color(0xFF6A4B7F),
          Color(0xFFF3ECD4),
          Color(0xFF46376B),
          Color(0xFF2F264F),
          Color(0xFF1D1836),
        ],
      };
      for (final p in Prahar.values) {
        final c = DiyaColors.of(p);
        expect(
          [c.wall, c.ink, c.skyTop, c.skyBottom, c.sun, ...c.hills],
          design[p],
          reason: p.name,
        );
        expect(
          [c.cream, c.gold, c.onGold, c.clay],
          const [
            Color(0xFFFBEED6),
            Color(0xFFF2B33D),
            Color(0xFF33130A),
            Color(0xFFD9793A),
          ],
        );
      }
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
      check(t.target, 'Mukta', 17, 1.5);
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
