// A budget with a custom period, such as a trip, is completed once its end
// date has passed. It can still be picked for new transactions for a few more
// days, for expenses that are entered late. Repeating budgets never complete.
class BudgetCompletion {
  static const int daysToAddLateTransactions = 7;

  static bool isCompleted({
    required bool isCustomPeriod,
    required DateTime endDate,
    required DateTime now,
  }) =>
      _isPastDay(isCustomPeriod, endDate, now, 0);

  static bool isHiddenWhenAdding({
    required bool isCustomPeriod,
    required DateTime endDate,
    required DateTime now,
  }) =>
      _isPastDay(isCustomPeriod, endDate, now, daysToAddLateTransactions);

  // The end date itself still counts as part of the budget
  static bool _isPastDay(
      bool isCustomPeriod, DateTime endDate, DateTime now, int extraDays) {
    if (isCustomPeriod == false) return false;
    DateTime lastDay =
        DateTime(endDate.year, endDate.month, endDate.day + extraDays);
    return DateTime(now.year, now.month, now.day).isAfter(lastDay);
  }
}
