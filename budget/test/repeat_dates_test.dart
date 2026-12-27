import 'package:budget/struct/repeatDates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a month that is too short uses its last day', () {
    expect(RepeatDates.next(DateTime(2027, 1, 31, 10, 30), months: 1),
        DateTime(2027, 2, 28, 10, 30));
    expect(RepeatDates.next(DateTime(2028, 1, 31), months: 1),
        DateTime(2028, 2, 29));
    expect(RepeatDates.next(DateTime(2026, 12, 31), months: 2),
        DateTime(2027, 2, 28));
  });

  test('goes back to the day it was set up with', () {
    final february = DateTime(2027, 2, 28, 10, 30);
    final anchor =
        RepeatDates.anchorDay(february, [DateTime(2027, 1, 31, 10, 30)]);
    expect(anchor, 31);
    expect(RepeatDates.next(february, months: 1, anchorDay: anchor),
        DateTime(2027, 3, 31, 10, 30));
  });

  test('the set up day is only used when it can have been cut short', () {
    // Moved to the 15th by hand
    expect(
        RepeatDates.anchorDay(
            DateTime(2027, 3, 15, 10), [DateTime(2027, 1, 31, 10)]),
        15);
    // Paid on the 31st at another time, but due on the 28th
    expect(
        RepeatDates.anchorDay(
            DateTime(2027, 2, 28, 10), [DateTime(2027, 1, 31, 18, 5)]),
        28);
  });

  test('29 February repeats yearly on the last day of February', () {
    final next = RepeatDates.next(DateTime(2028, 2, 29), years: 1);
    expect(next, DateTime(2029, 2, 28));
    expect(RepeatDates.next(DateTime(2031, 2, 28), years: 1, anchorDay: 29),
        DateTime(2032, 2, 29));
  });

  test('days and weeks run on into the next month', () {
    expect(RepeatDates.next(DateTime(2027, 1, 31), days: 7),
        DateTime(2027, 2, 7));
  });

  test('a payment later on the end date still happens', () {
    final end = DateTime(2027, 3, 10);
    expect(RepeatDates.isAfterEnd(DateTime(2027, 3, 10, 22), end), isFalse);
    expect(RepeatDates.isAfterEnd(DateTime(2027, 3, 11), end), isTrue);
    expect(RepeatDates.count(DateTime(2027, 1, 10, 22), end, months: 1), 3);
  });

  test('counts month ends', () {
    // 31 Jan, 28 Feb, 31 Mar, 30 Apr
    expect(
        RepeatDates.count(DateTime(2027, 1, 31), DateTime(2027, 4, 30),
            months: 1),
        4);
    expect(RepeatDates.count(DateTime(2027, 1, 2), DateTime(2027, 1, 1)), 0);
    expect(
        RepeatDates.count(DateTime(2027), DateTime(2099), days: 1), isNull);
  });
}
