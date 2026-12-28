import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/theme/diya_text.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:material_ui/material_ui.dart';

/// Dresses Material's own widgets in the colours and text of a prahar.
abstract final class AppTheme {
  static ThemeData of(Prahar p) {
    final colors = DiyaColors.of(p);
    const text = DiyaText.standard;

    return ThemeData(
      colorScheme: ColorScheme.dark(
        primary: colors.gold,
        onPrimary: colors.onGold,
        secondary: colors.clay,
        onSecondary: colors.onGold,
        surface: colors.wall,
        onSurface: colors.cream,
        onSurfaceVariant: colors.soft,
        outline: colors.creamOver(0.4),
        outlineVariant: colors.line,
        surfaceTint: Colors.transparent,
      ),
      scaffoldBackgroundColor: colors.wall,
      canvasColor: colors.wall,
      dividerColor: colors.line,
      textTheme: TextTheme(
        titleLarge: text.title,
        titleMedium: text.section,
        bodyLarge: text.body,
        bodyMedium: text.body,
        bodySmall: text.small,
      ).apply(bodyColor: colors.cream),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colors.gold,
        selectionColor: colors.gold.withValues(alpha: 0.35),
        selectionHandleColor: colors.gold,
      ),
      // DiyaField draws the box itself, because Material's border always
      // animates and cannot be told to keep still.
      inputDecorationTheme: InputDecorationTheme(
        border: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        constraints: const BoxConstraints(minHeight: 48),
        floatingLabelBehavior: FloatingLabelBehavior.never,
        hintFadeDuration: Duration.zero,
        hintStyle: text.body.copyWith(color: colors.creamOver(0.68)),
      ),
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      extensions: [colors, text],
    );
  }
}
