import 'package:diya/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// The day's title and the raga under it, for a window of [width]. Each stays
/// on one line, so that neither can reach the sun or the hills.
class SkyTitle extends StatelessWidget {
  const new({
    required this.title,
    required this.caption,
    required this.color,
    required this.width,
    super.key,
  });

  static const _longestHero = 8;

  // Shares of the window. The arch is narrower where the title is.
  static const double _titleWidth = 228 / 380;
  static const double _captionWidth = 272 / 380;

  final String title;
  final String caption;
  final Color color;
  final double width;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final isLong = title.characters.length > _longestHero;

    return MergeSemantics(
      child: Semantics(
        header: true,
        child: SizedBox(
          width: width,
          child: Column(
            children: [
              _Line(
                title,
                style: (isLong ? text.heroLong : text.hero).copyWith(
                  color: color,
                ),
                width: width * _titleWidth,
                // Already the largest text in the app, with no room for more.
                scaler: TextScaler.noScaling,
              ),
              const SizedBox(height: 4),
              _Line(
                caption,
                style: text.small.copyWith(color: color),
                width: width * _captionWidth,
                scaler: MediaQuery.textScalerOf(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One line of text, made smaller only if it is wider than [width].
class _Line extends StatelessWidget {
  const new(
    this.text, {
    required this.style,
    required this.width,
    required this.scaler,
  });

  final String text;
  final TextStyle style;
  final double width;
  final TextScaler scaler;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, style: style, textScaler: scaler, softWrap: false),
    ),
  );
}
