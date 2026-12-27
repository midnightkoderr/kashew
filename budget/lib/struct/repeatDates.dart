import 'dart:math';

// The dates of repeating transactions. A date that doesn't exist in a month,
// such as 31 February, becomes the last day of that month.
class RepeatDates {
  // The date one period after `date`. `anchorDay` is the day of the month the
  // repeat was set up with: 28 February goes back to 31 March when it is 31.
  static DateTime next(
    DateTime date, {
    int years = 0,
    int months = 0,
    int days = 0,
    int? anchorDay,
  }) {
    int year = date.year + years;
    int month = date.month + months;
    int day = date.day;
    if (years != 0 || months != 0) {
      int lastDay = DateTime(year, month + 1, 0).day;
      day = min(anchorDay ?? date.day, lastDay);
    }
    return DateTime(year, month, day + days, date.hour, date.minute,
        date.second, date.millisecond);
  }

  static bool isLastDayOfMonth(DateTime date) =>
      DateTime(date.year, date.month, date.day + 1).day == 1;

  // The end date still counts, whatever the time of day
  static bool isAfterEnd(DateTime date, DateTime endDate) =>
      DateTime(date.year, date.month, date.day)
          .isAfter(DateTime(endDate.year, endDate.month, endDate.day));

  // How many dates there are from `first` up to and including the end date.
  // Returns null when there are more than `limit`.
  static int? count(
    DateTime first,
    DateTime endDate, {
    int years = 0,
    int months = 0,
    int days = 0,
    int limit = 999,
  }) {
    int count = 0;
    while (true) {
      // Always from the first date, so a short month doesn't move later dates
      DateTime date = next(first,
          years: years * count, months: months * count, days: days * count);
      if (isAfterEnd(date, endDate)) return count;
      count++;
      if (count > limit) return null;
    }
  }

  // The day of the month a repeat was set up with, found from its earlier
  // dates. Only needed on the last day of a month, where the day may have been
  // cut short. Dates with another time of day are skipped: those were changed,
  // for example to the moment the payment was marked as paid.
  static int anchorDay(DateTime date, Iterable<DateTime> earlierDates) {
    if (isLastDayOfMonth(date) == false) return date.day;
    return earlierDates
        .where((earlier) =>
            earlier.hour == date.hour &&
            earlier.minute == date.minute &&
            earlier.second == date.second)
        .fold(date.day, (day, earlier) => max(day, earlier.day));
  }
}
