import 'dart:math';

import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/shared/widgets/resolved_text_style.dart';
import 'package:material_ui/material_ui.dart';

/// The day's title and the raga under it, in a space of [size]. They shrink
/// only when a word is too wide, or the lines too many, for that space.
class SkyTitle extends StatelessWidget {
  const new({
    required this.title,
    required this.caption,
    required this.color,
    required this.size,
    super.key,
  });

  static const _longestHero = 8;

  final String title;
  final String caption;
  final Color color;
  final Size size;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final isLong = title.characters.length > _longestHero;
    final style = (isLong ? text.heroLong : text.hero).copyWith(color: color);

    return MergeSemantics(
      child: SizedBox.fromSize(
        size: size,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: size.width,
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: max(size.width, _widestWord(context, style)),
                    ),
                    child: Text(
                      title,
                      style: style,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  caption,
                  style: text.small.copyWith(color: color),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  double _widestWord(BuildContext context, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: title, style: style.resolvedIn(context)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.minIntrinsicWidth.ceilToDouble();
    painter.dispose();
    return width;
  }
}
