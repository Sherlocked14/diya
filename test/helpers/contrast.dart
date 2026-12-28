import 'dart:math';
import 'dart:ui';

/// The WCAG contrast ratio of two opaque colours, from 1 to 21.
double contrast(Color a, Color b) {
  final first = _luminance(a);
  final second = _luminance(b);
  return (max(first, second) + 0.05) / (min(first, second) + 0.05);
}

double _luminance(Color color) =>
    0.2126 * _linear(color.r) +
    0.7152 * _linear(color.g) +
    0.0722 * _linear(color.b);

double _linear(double channel) => channel <= 0.04045
    ? channel / 12.92
    : pow((channel + 0.055) / 1.055, 2.4).toDouble();
