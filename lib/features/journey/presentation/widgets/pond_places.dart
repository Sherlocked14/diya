import 'dart:math';
import 'dart:ui';

const _perRow = 2;
const _rowHeight = 128.0;
const _top = 14.0;

/// Room under the last row for its reflections.
const _bottom = 22.0;

/// The least room between two lotuses, one above the other.
const _gap = 24.0;

/// How far a lotus may lie above or below the middle of its row.
const _drift = 11.0;

/// How deep the water of a day with [count] lotuses is.
double pondHeight(int count) =>
    _top + (count / _perRow).ceil() * _rowHeight + _bottom;

/// Where each lotus of [day] lies on water that is [width] wide, larger for a
/// longer sitting.
///
/// The places look scattered but follow from the number of the day, so they are
/// always the same. Another lotus at the end moves none of the others.
List<Rect> pondPlaces({
  required int day,
  required Iterable<Duration> lengths,
  required double width,
}) {
  final random = Random(day * 31 + 7);
  final cell = width / _perRow;
  final places = <Rect>[];
  var order = <int>[];
  for (final (i, length) in lengths.indexed) {
    if (i % _perRow == 0) {
      order = [for (var k = 0; k < _perRow; k++) k]..shuffle(random);
    }
    final size = min(_widthOf(length), cell);
    final center = Offset(
      (order[i % _perRow] + 0.5) * cell +
          (random.nextDouble() - 0.5) * (cell - size),
      _top +
          (i ~/ _perRow + 0.5) * _rowHeight +
          (random.nextDouble() * 2 - 1) * _drift,
    );
    places.add(
      Rect.fromCenter(center: center, width: size, height: _rowHeight - _gap),
    );
  }
  return places;
}

/// 92 for a quarter of an hour, and 152 for an hour and a half.
double _widthOf(Duration length) =>
    lerpDouble(92, 152, ((length.inMinutes - 15) / 75).clamp(0, 1))!;
