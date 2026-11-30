import 'package:flutter_test/flutter_test.dart';
import 'package:thanal/core/utils/formatters.dart';

void main() {
  test('inrShort: full under a lakh, then lakh and crore', () {
    expect(Formatters.inrShort(45000), '₹45,000');
    expect(Formatters.inrShort(100000), '₹1 L');
    expect(Formatters.inrShort(150000), '₹1.5 L');
    expect(Formatters.inrShort(1050000), '₹10.5 L');
    expect(Formatters.inrShort(10000000), '₹1 Cr');
    expect(Formatters.inrShort(12345678), '₹1.23 Cr');
  });

  test('inWords reads like a cheque', () {
    expect(Formatters.inWords(500), 'five hundred');
    expect(Formatters.inWords(150000), 'one lakh fifty thousand');
    expect(Formatters.inWords(10000000), 'one crore');
    expect(Formatters.inWords(10150000), 'one crore one lakh fifty thousand');
    expect(Formatters.inWords(45999), 'forty-five thousand nine hundred ninety-nine');
  });
}
