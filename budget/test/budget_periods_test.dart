import 'package:budget/struct/budgetPeriods.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void check(DateTime start, DateTime date, DateTime from, DateTime to,
      {int years = 0, int months = 0, int days = 0}) {
    final period = BudgetPeriods.periodAt(start, date,
        years: years, months: months, days: days);
    expect(period?.start, from);
    expect(period?.end, to);
  }

  test('a budget from the 31st uses the last day of shorter months', () {
    final start = DateTime(2027, 1, 31);
    check(start, DateTime(2027, 2, 10), start, DateTime(2027, 2, 27),
        months: 1);
    check(start, DateTime(2027, 3, 1, 0, 0, 1), DateTime(2027, 2, 28),
        DateTime(2027, 3, 30),
        months: 1);
    check(start, DateTime(2027, 4, 1, 12), DateTime(2027, 3, 31),
        DateTime(2027, 4, 29),
        months: 1);
  });

  test('periods before the start date', () {
    check(DateTime(2027, 3, 31), DateTime(2027, 3, 1, 12),
        DateTime(2027, 2, 28), DateTime(2027, 3, 30),
        months: 1);
  });

  test('ordinary periods', () {
    check(DateTime(2027, 1, 5), DateTime(2027, 3, 4, 23), DateTime(2027, 2, 5),
        DateTime(2027, 3, 4),
        months: 1);
    check(DateTime(2027, 1, 4), DateTime(2027, 1, 20), DateTime(2027, 1, 18),
        DateTime(2027, 1, 24),
        days: 7);
    check(DateTime(2028, 2, 29), DateTime(2029, 3, 1), DateTime(2029, 2, 28),
        DateTime(2030, 2, 27),
        years: 1);
  });

  test('midnight belongs to the period that ends there', () {
    check(DateTime(2027, 1, 5), DateTime(2027, 2, 5), DateTime(2027, 1, 5),
        DateTime(2027, 2, 4),
        months: 1);
  });
}
