import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Keeps text to [max] code points, which is how the database counts, without
/// cutting a letter in half.
class RuneLimitFormatter extends TextInputFormatter {
  const new(this.max);

  final int max;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.runes.length <= max) return newValue;
    // A keyboard loses its place if text changes while it is composing. The
    // limit applies as soon as it finishes.
    if (newValue.isComposingRangeValid && !newValue.composing.isCollapsed) {
      return newValue;
    }

    final (start, end) = _added(oldValue, newValue.text);
    final before = newValue.text.substring(0, start);
    final after = newValue.text.substring(end);
    final room = max - before.runes.length - after.runes.length;
    if (room < 0) return _valueOf(_cut(newValue.text, max));
    return _valueOf(
      before + _cut(newValue.text.substring(start, end), room),
      after,
    );
  }

  /// The part of [text] that was not in [old], so that a full field refuses new
  /// text instead of dropping its last words.
  static (int, int) _added(TextEditingValue old, String text) {
    if (old.isComposingRangeValid && !old.composing.isCollapsed) {
      final start = old.composing.start;
      final end = text.length - (old.text.length - old.composing.end);
      if (end >= start &&
          text.startsWith(old.text.substring(0, start)) &&
          text.endsWith(old.text.substring(old.composing.end))) {
        return (start, end);
      }
    }

    final before = old.text.runes.toList();
    final now = text.runes.toList();
    final shorter = min(before.length, now.length);
    var head = 0;
    while (head < shorter && before[head] == now[head]) {
      head++;
    }
    var tail = 0;
    while (tail < shorter - head &&
        before[before.length - 1 - tail] == now[now.length - 1 - tail]) {
      tail++;
    }
    return (
      String.fromCharCodes(now.take(head)).length,
      String.fromCharCodes(now.take(now.length - tail)).length,
    );
  }

  /// As many whole letters of [text] as fit in [room] code points.
  static String _cut(String text, int room) {
    final kept = StringBuffer();
    var left = room;
    for (final letter in text.characters) {
      left -= letter.runes.length;
      if (left < 0) break;
      kept.write(letter);
    }
    return kept.toString();
  }

  static TextEditingValue _valueOf(String before, [String after = '']) =>
      TextEditingValue(
        text: before + after,
        selection: TextSelection.collapsed(offset: before.length),
      );
}
