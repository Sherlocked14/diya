import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Keeps text to [max] code points, which is how the database counts. A full
/// field refuses new letters and never gives up the ones it has.
///
/// It remembers the text it is waiting to cut, so each field needs its own.
class RuneLimitFormatter extends TextInputFormatter {
  new(this.max);

  final int max;

  /// Text that is over the limit while the keyboard composes, with the last
  /// text before it that was not.
  ({String over, String before})? _waiting;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final before = _lastWithin(oldValue.text);
    _waiting = null;
    if (_fits(newValue.text)) return newValue;
    // A keyboard loses its place if text changes while it is composing. The
    // limit applies as soon as it finishes.
    if (newValue.isComposingRangeValid && !newValue.composing.isCollapsed) {
      _waiting = (over: newValue.text, before: before);
      return newValue;
    }

    final selection = oldValue.selection;
    return _refuse(
      before,
      newValue,
      replacesSelection: selection.isValid && !selection.isCollapsed,
    );
  }

  /// What [value] becomes once the word being composed is finished.
  TextEditingValue settle(TextEditingValue value) {
    final settled = value.copyWith(composing: TextRange.empty);
    if (_fits(value.text)) return settled;
    final selection = value.selection;
    return _refuse(
      _lastWithin(value.text),
      settled,
      replacesSelection: selection.isValid && !selection.isCollapsed,
    );
  }

  bool _fits(String text) => text.runes.length <= max;

  String _lastWithin(String text) {
    if (_fits(text)) return text;
    final waiting = _waiting;
    // Anything else over the limit was put there from outside.
    return waiting?.over == text ? waiting!.before : _cut(text.characters, max);
  }

  TextEditingValue _refuse(
    String before,
    TextEditingValue value, {
    required bool replacesSelection,
  }) {
    final old = before.characters.toList();
    final now = value.text.characters.toList();
    final cursor = math.max(0, value.selection.extentOffset);
    final afterCursor = value.text.substring(cursor).characters.length;

    // Letters are added just before the cursor. Matching what follows it first
    // finds the right one of two equal letters.
    var tail = _sameAtEnd(old, now, 0, afterCursor);
    final head = _sameAtStart(old, now, tail);
    tail = _sameAtEnd(old, now, head, old.length);

    final start = now.take(head).join().length;
    final end = value.text.length - now.skip(now.length - tail).join().length;
    final removed = old.sublist(head, old.length - tail).join();
    var kept = removed;
    if (removed.isEmpty || replacesSelection) {
      final rest = value.text.replaceRange(start, end, '');
      final added = _cut(
        value.text.substring(start, end).characters,
        max - rest.runes.length,
      );
      if (added.isNotEmpty) kept = added;
    }

    int move(int offset) {
      if (offset <= start) return offset;
      if (offset >= end) return offset - (end - start) + kept.length;
      return start + math.min(offset - start, kept.length);
    }

    return TextEditingValue(
      text: value.text.replaceRange(start, end, kept),
      selection: value.selection.copyWith(
        baseOffset: move(value.selection.baseOffset),
        extentOffset: move(value.selection.extentOffset),
      ),
    );
  }

  static int _sameAtStart(List<String> a, List<String> b, int tail) {
    final most = math.min(a.length, b.length) - tail;
    var count = 0;
    while (count < most && a[count] == b[count]) {
      count++;
    }
    return count;
  }

  static int _sameAtEnd(List<String> a, List<String> b, int head, int limit) {
    final most = math.min(math.min(a.length, b.length) - head, limit);
    var count = 0;
    while (count < most && a[a.length - 1 - count] == b[b.length - 1 - count]) {
      count++;
    }
    return count;
  }

  /// As many whole letters of [text] as fit in [room] code points.
  static String _cut(Characters text, int room) {
    final kept = StringBuffer();
    var left = room;
    for (final letter in text) {
      left -= letter.runes.length;
      if (left < 0) break;
      kept.write(letter);
    }
    return kept.toString();
  }
}
