import 'package:budget/struct/csvColumns.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads column names in many styles', () {
    expect(CsvColumns.normalize(' Withdrawal Amt. (INR) '), 'withdrawal amt');
    expect(CsvColumns.normalize('FormattedDate'), 'formatteddate');
    expect(CsvColumns.directionIndex(['Date', 'Amount', 'Dr / Cr']), 2);
    expect(CsvColumns.directionIndex(['Date', 'Amount']), null);
  });

  test('money out is negative, money in is positive', () {
    expect(CsvColumns.fromTwoColumns(withdrawal: 50), -50);
    expect(CsvColumns.fromTwoColumns(withdrawal: 0, deposit: 200), 200);
    expect(CsvColumns.fromTwoColumns(withdrawal: 0), null);
    expect(CsvColumns.applyDirection(50, 'DR'), -50);
    expect(CsvColumns.applyDirection(-50, 'Credit'), 50);
    // The type column of our own export says something else
    expect(CsvColumns.applyDirection(-50, 'TransactionSpecialType.credit'), -50);
  });

  test('finds a used title in the text of a statement', () {
    const titles = ['Pay', 'Zomato', 'Zomato Gold', 'ab'];
    expect(CsvColumns.findSavedTitle('UPI-ZOMATO-1234@bank', titles), 1);
    expect(CsvColumns.findSavedTitle('UPI/Zomato Gold/99', titles), 2);
    // Only whole words
    expect(CsvColumns.findSavedTitle('PAYMENT TO RAVI', titles), null);
    expect(CsvColumns.findSavedTitle('ab', titles), null);
    expect(CsvColumns.findSavedTitle('', titles), null);
  });
}
