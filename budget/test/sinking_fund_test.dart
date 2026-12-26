import 'package:budget/struct/sinkingFund.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SinkingFundPlan.countMonthlyTransfers', () {
    test('counts every month up to and including the due day', () {
      // 26 Dec, 26 Jan, 26 Feb, 26 Mar: the next one, 26 Apr, is after 2 Apr
      expect(
        SinkingFundPlan.countMonthlyTransfers(
            DateTime(2026, 12, 26, 9), DateTime(2027, 4, 2)),
        4,
      );
    });

    test('a transfer later on the due day still counts', () {
      expect(
        SinkingFundPlan.countMonthlyTransfers(
            DateTime(2026, 4, 2, 18), DateTime(2027, 4, 2)),
        13,
      );
    });

    test('a full year from the day after paying is 12 transfers', () {
      expect(
        SinkingFundPlan.countMonthlyTransfers(
            DateTime(2027, 4, 3), DateTime(2028, 4, 2)),
        12,
      );
    });

    test('nothing fits when the due date has passed', () {
      expect(
        SinkingFundPlan.countMonthlyTransfers(
            DateTime(2027, 4, 3), DateTime(2027, 4, 2)),
        0,
      );
    });

    test('follows the app when a month is too short for the day', () {
      // Like repeating transactions: 31 Jan + 1 month is 3 Mar, then 3 Apr
      expect(
        SinkingFundPlan.countMonthlyTransfers(
            DateTime(2027, 1, 31), DateTime(2027, 4, 2)),
        2,
      );
    });
  });

  group('SinkingFundPlan.plan', () {
    test('splits what is left equally across the months', () {
      final plan = SinkingFundPlan.plan(
        target: 150000,
        saved: 0,
        dueDate: DateTime(2027, 4, 2),
        firstTransfer: DateTime(2026, 12, 26),
      )!;
      expect(plan.months, 4);
      expect(plan.perMonth, 37500);
      expect(plan.remaining, 150000);
    });

    test('money already saved is taken off first', () {
      final plan = SinkingFundPlan.plan(
        target: 150000,
        saved: 30000,
        dueDate: DateTime(2028, 4, 2),
        firstTransfer: DateTime(2027, 4, 3),
      )!;
      expect(plan.months, 12);
      expect(plan.perMonth, 10000);
    });

    test('rounds up to the cent so the goal is reached', () {
      final plan = SinkingFundPlan.plan(
        target: 100,
        saved: 0,
        dueDate: DateTime(2027, 3, 1),
        firstTransfer: DateTime(2027, 1, 1),
      )!;
      expect(plan.months, 3);
      expect(plan.perMonth, 33.34);
      expect(plan.perMonth * plan.months, greaterThanOrEqualTo(100));
    });

    test('no plan once the goal is reached', () {
      expect(
        SinkingFundPlan.plan(
          target: 150000,
          saved: 150000,
          dueDate: DateTime(2027, 4, 2),
          firstTransfer: DateTime(2026, 12, 26),
        ),
        isNull,
      );
    });

    test('no plan after the due date', () {
      expect(
        SinkingFundPlan.plan(
          target: 150000,
          saved: 0,
          dueDate: DateTime(2026, 4, 2),
          firstTransfer: DateTime(2026, 12, 26),
        ),
        isNull,
      );
    });
  });
}
