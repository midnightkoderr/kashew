import 'package:budget/struct/amountParser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void expectAmounts(String decimalSeparator, Map<String, double?> amounts) {
    amounts.forEach((text, amount) {
      expect(parseAmountText(text, decimalSeparator: decimalSeparator), amount,
          reason: '"$text" with decimal separator "$decimalSeparator"');
    });
  }

  test('reads numbers with a decimal point', () {
    expectAmounts('.', {
      '500': 500,
      '12.5': 12.5,
      '.50': 0.5,
      '1,234.56': 1234.56,
      '1,50,000.00': 150000,
      '1,50,000': 150000,
      '1,234': 1234,
      '1.234': 1.234,
      '1.234,56': 1234.56,
      '12,50': 12.5,
      "1'234.50": 1234.5,
      '1 234 567.50': 1234567.5,
      '0': 0,
    });
  });

  test('reads numbers with a decimal comma', () {
    expectAmounts(',', {
      '1.234,56': 1234.56,
      '1.234.567': 1234567,
      '1.234': 1234,
      '1,234': 1.234,
      '1234.5': 1234.5,
      '0,75': 0.75,
    });
  });

  test('ignores currencies', () {
    expectAmounts('.', {
      '₹1,50,000.00': 150000,
      'Rs.500': 500,
      'Rs. 499.00': 499,
      'INR 25': 25,
      '\$ 12.99': 12.99,
      '500/-': 500,
    });
  });

  test('knows when an amount is negative', () {
    expectAmounts('.', {
      '-50': -50,
      '−50.25': -50.25,
      '- ₹ 500': -500,
      '₹-500': -500,
      '500-': -500,
      '(500.00)': -500,
      '(₹500)': -500,
      '500.00 Dr': -500,
      '500.00 Cr': 500,
      '500 (food)': 500,
      '-0': 0,
    });
  });

  test('returns null without a number', () {
    expectAmounts('.', {'': null, 'abc': null, '-': null, '.': null});
  });
}
