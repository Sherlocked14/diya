import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/shared/widgets/resolved_text_style.dart';
import 'package:material_ui/material_ui.dart';

/// Lines of Urdu, all at the largest size that keeps each one whole.
class UrduLines extends StatelessWidget {
  const new({required this.lines, super.key});

  static const _smallest = 17.0;

  /// Lines too long even for [_smallest] wrap, so they can be larger again.
  static const _wrapped = 21.0;

  static const _urdu = Locale('ur');

  final List<String> lines;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final style = _fittingStyle(context, constraints.maxWidth);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final line in lines)
            Text(
              line,
              style: style,
              locale: _urdu,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.start,
            ),
        ],
      );
    },
  );

  TextStyle _fittingStyle(BuildContext context, double width) {
    final largest = context.text.verseUrdu.resolvedIn(context);
    for (var size = largest.fontSize!; size >= _smallest; size--) {
      final style = largest.copyWith(fontSize: size);
      if (lines.every((line) => _width(context, line, style) <= width)) {
        return style;
      }
    }
    return largest.copyWith(fontSize: _wrapped);
  }

  double _width(BuildContext context, String line, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: line, style: style, locale: _urdu),
      locale: _urdu,
      textDirection: TextDirection.rtl,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }
}
