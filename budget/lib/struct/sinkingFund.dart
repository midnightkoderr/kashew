// Sinking funds: save toward a goal with a due date by setting aside an equal
// amount every month, then pay the whole amount on the due date. For example,
// a PPF deposit made once on 2 April from money put aside each month.
//
// The plan is worked out from the goal itself, so there is no database change.
// The monthly money is a repeating transfer whose receiving half is added to
// the goal, so the goal shows how much has been put aside so far.

class SinkingFundPlan {
  const SinkingFundPlan({
    required this.months,
    required this.perMonth,
    required this.remaining,
  });

  // How many monthly transfers fit from the first one up to the due date
  final int months;
  // The amount of each transfer, rounded up to the cent so the goal is reached
  final double perMonth;
  // What is still missing from the goal
  final double remaining;

  // The plan to reach `target` by `dueDate` when `saved` is already put aside.
  // The first transfer is on `firstTransfer` and the rest follow monthly on the
  // same day. Returns null when there is nothing left to save or no transfer
  // fits before the due date.
  static SinkingFundPlan? plan({
    required double target,
    required double saved,
    required DateTime dueDate,
    required DateTime firstTransfer,
  }) {
    double remaining = target - saved;
    if (remaining <= 0) return null;
    int months = countMonthlyTransfers(firstTransfer, dueDate);
    if (months <= 0) return null;
    double perMonth = (remaining / months * 100).ceilToDouble() / 100;
    return SinkingFundPlan(
      months: months,
      perMonth: perMonth,
      remaining: remaining,
    );
  }

  // Counts the monthly dates from `first` that fall on or before the due day.
  // Each date is the one before plus a month, the way the app creates the next
  // repeating transaction, so the count matches the transfers it will create.
  static int countMonthlyTransfers(DateTime first, DateTime dueDate) {
    DateTime lastMoment = endOfDay(dueDate);
    int count = 0;
    DateTime current = first;
    while (!current.isAfter(lastMoment) && count < 1200) {
      count++;
      current = DateTime(
        current.year,
        current.month + 1,
        current.day,
        current.hour,
        current.minute,
        current.second,
      );
    }
    return count;
  }

  static DateTime endOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day, 23, 59, 59);
}
