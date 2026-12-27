import 'package:budget/struct/budgetAlerts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  int level(double spent, double limit) =>
      BudgetAlerts.levelFor(spent: spent, limit: limit);

  test('levels are reached exactly at 80% and 100%', () {
    expect(level(0, 1000), 0);
    expect(level(799.99, 1000), 0);
    expect(level(800, 1000), 80);
    expect(level(999.99, 1000), 80);
    expect(level(1000, 1000), 100);
    expect(level(5000, 1000), 100);
    // 0.1 + 0.2 is 0.30000000000000004
    expect(level(0.1 + 0.2, 0.3), 100);
    expect(level(0.7 + 0.1, 0.8), 100);
  });

  test('a budget without a limit never alerts', () {
    expect(level(10, 0), 0);
    expect(level(-10, 1000), 0);
  });

  ({Map<String, String> remembered, List<String> toAlert}) check(
          Map<String, dynamic>? previous, int level, {int period = 1}) =>
      BudgetAlerts.compare(
          previous: previous,
          current: {'a': (periodStart: period, level: level)});

  test('nothing is reported the first time', () {
    final first = check(null, 100);
    expect(first.toAlert, isEmpty);
    expect(first.remembered, {'a': '1|100'});
  });

  test('each level alerts once per period', () {
    var result = check({}, 80);
    expect(result.toAlert, ['a']);
    result = check(result.remembered, 80);
    expect(result.toAlert, isEmpty);
    result = check(result.remembered, 100);
    expect(result.toAlert, ['a']);
    result = check(result.remembered, 100);
    expect(result.toAlert, isEmpty);
    // The next period starts over
    result = check(result.remembered, 0, period: 2);
    expect(result.toAlert, isEmpty);
    expect(check(result.remembered, 80, period: 2).toAlert, ['a']);
    expect(check({'a': '1|100'}, 100, period: 2).toAlert, ['a']);
  });

  test('going back under a level lets it alert again', () {
    final lower = check({'a': '1|100'}, 0);
    expect(lower.toAlert, isEmpty);
    expect(check(lower.remembered, 80).toAlert, ['a']);
  });

  test('damaged and deleted entries are dropped', () {
    final result = check({'a': 'x', 'gone': '1|100'}, 80);
    expect(result.toAlert, ['a']);
    expect(result.remembered.keys, ['a']);
  });
}
