import 'package:budget/struct/repeatDates.dart';

// The periods of a repeating budget. A budget that starts on the 31st starts on
// the last day of shorter months, and goes back to the 31st after them.
class BudgetPeriods {
  // The period that contains `date`. `end` is its last day. A date at exactly
  // midnight belongs to the period that ends there.
  // Returns null when it is more than `limit` periods away from `firstStart`.
  static ({DateTime start, DateTime end})? periodAt(
    DateTime firstStart,
    DateTime date, {
    int years = 0,
    int months = 0,
    int days = 0,
    int limit = 10000,
  }) {
    // Always from the first start, so a short month doesn't move later periods
    DateTime startOf(int period) => RepeatDates.next(firstStart,
        years: years * period, months: months * period, days: days * period);

    int step = date.isAfter(startOf(0)) ? 1 : -1;
    for (int period = step == 1 ? 0 : -1, i = 0; i < limit; period += step, i++) {
      DateTime start = startOf(period);
      DateTime next = startOf(period + 1);
      if (date.isAfter(start) && date.isAfter(next) == false) {
        return (
          start: start,
          end: DateTime(next.year, next.month, next.day - 1),
        );
      }
    }
    return null;
  }
}
