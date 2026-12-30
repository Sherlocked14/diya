import 'package:diya/shared/widgets/resolved_text_style.dart';
import 'package:material_ui/material_ui.dart';

/// Text that wraps between words, and becomes smaller when a single word is
/// wider than the line. A plain [Text] would cut that word in two.
class WholeWords extends StatelessWidget {
  const new(this.text, {required this.style, this.textAlign, super.key});

  final String text;
  final TextStyle style;
  final TextAlign? textAlign;

  /// How much of the line a word may fill once it is smaller. Its letters are
  /// rounded one by one, so aiming for the whole line could still cut it.
  static const _room = 0.995;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final longest = _longestWord(context);
      if (longest <= width) {
        return Text(text, style: style, textAlign: textAlign);
      }

      final size = style.resolvedIn(context).fontSize!;
      // Scaled here, because the phone may enlarge small text more than large.
      final scaled = MediaQuery.textScalerOf(context).scale(size);
      return Text(
        text,
        style: style.copyWith(fontSize: scaled * width * _room / longest),
        textAlign: textAlign,
        textScaler: TextScaler.noScaling,
      );
    },
  );

  double _longestWord(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style.resolvedIn(context)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.minIntrinsicWidth;
    painter.dispose();
    return width;
  }
}
