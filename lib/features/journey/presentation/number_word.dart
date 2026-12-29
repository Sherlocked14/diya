const _words = [
  'One',
  'Two',
  'Three',
  'Four',
  'Five',
  'Six',
  'Seven',
  'Eight',
  'Nine',
];

/// Writes [number], which is above zero, as a word up to nine and in digits
/// after that.
String numberWord(int number) =>
    number <= _words.length ? _words[number - 1] : '$number';
