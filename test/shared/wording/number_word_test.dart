import 'package:diya/shared/wording/number_word.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a number in a sentence is a word up to nine', () {
    expect(numberWord(1), 'One');
    expect(numberWord(9), 'Nine');
    expect(numberWord(10), '10');
    expect(numberWord(23), '23');
  });

  test('a number in a heading is written in words up to 99', () {
    expect(numberInWords(1), 'One');
    expect(numberInWords(10), 'Ten');
    expect(numberInWords(19), 'Nineteen');
    expect(numberInWords(20), 'Twenty');
    expect(numberInWords(23), 'Twenty-three');
    expect(numberInWords(40), 'Forty');
    expect(numberInWords(99), 'Ninety-nine');
    expect(numberInWords(100), '100');
  });
}
