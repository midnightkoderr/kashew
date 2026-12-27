import 'package:budget/struct/budgetCompletion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final end = DateTime(2026, 9, 6);

  bool completed(DateTime now, {bool custom = true}) =>
      BudgetCompletion.isCompleted(
          isCustomPeriod: custom, endDate: end, now: now);
  bool hidden(DateTime now, {bool custom = true}) =>
      BudgetCompletion.isHiddenWhenAdding(
          isCustomPeriod: custom, endDate: end, now: now);

  test('completed from the day after the end date', () {
    expect(completed(DateTime(2026, 9, 6, 23, 59)), isFalse);
    expect(completed(DateTime(2026, 9, 7)), isTrue);
  });

  test('can still be picked for 7 days after the end date', () {
    expect(hidden(DateTime(2026, 9, 7)), isFalse);
    expect(hidden(DateTime(2026, 9, 13, 23, 59)), isFalse);
    expect(hidden(DateTime(2026, 9, 14)), isTrue);
  });

  test('repeating budgets never complete', () {
    final later = DateTime(2027, 9, 6);
    expect(completed(later, custom: false), isFalse);
    expect(hidden(later, custom: false), isFalse);
  });
}
