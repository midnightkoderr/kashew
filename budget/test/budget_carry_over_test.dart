import 'package:budget/struct/budgetCarryOver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BudgetCarryOver.carryAfter', () {
    test('nothing carries before there is a previous period', () {
      expect(BudgetCarryOver.carryAfter(4000, []), 0);
    });

    test('unspent money carries into the next period', () {
      expect(BudgetCarryOver.carryAfter(4000, [2000]), 2000);
    });

    test('unspent money keeps adding up', () {
      expect(BudgetCarryOver.carryAfter(4000, [2000, 3000]), 3000);
    });

    test('overspending never lowers the next period below zero', () {
      expect(BudgetCarryOver.carryAfter(4000, [6000]), 0);
    });

    test('a carry is used up before the limit is touched', () {
      // 4000 left over, then 5000 spent of 4000 + 4000: 3000 left
      expect(BudgetCarryOver.carryAfter(4000, [0, 5000]), 3000);
    });

    test('overspending resets the carry', () {
      expect(BudgetCarryOver.carryAfter(4000, [0, 9000, 1000]), 3000);
    });
  });
}
