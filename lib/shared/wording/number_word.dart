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
  'Ten',
  'Eleven',
  'Twelve',
  'Thirteen',
  'Fourteen',
  'Fifteen',
  'Sixteen',
  'Seventeen',
  'Eighteen',
  'Nineteen',
];

const _tens = [
  'Twenty',
  'Thirty',
  'Forty',
  'Fifty',
  'Sixty',
  'Seventy',
  'Eighty',
  'Ninety',
];

/// Writes [number], which is above zero, as a word up to nine and in digits
/// after that.
String numberWord(int number) => number <= 9 ? _words[number - 1] : '$number';

/// Writes [number], which is above zero, in words up to ninety-nine, for a
/// heading.
String numberInWords(int number) {
  if (number > 99) return '$number';
  if (number <= _words.length) return _words[number - 1];
  final tens = _tens[number ~/ 10 - 2];
  final ones = number % 10;
  return ones == 0 ? tens : '$tens-${_words[ones - 1].toLowerCase()}';
}
