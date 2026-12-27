import 'package:budget/struct/commonDateFormats.dart';
import 'package:budget/struct/csvDates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  DateTime? parse(String text, {bool dayFirst = true}) => CsvDates.parse(text,
      dayFirst: dayFirst, formats: getCommonDateFormats(), locale: 'en_US');

  test('one clear date decides the order for the whole file', () {
    expect(CsvDates.isDayFirst(['05/06/2026', '25/12/2026']), isTrue);
    expect(CsvDates.isDayFirst(['05/06/2026', '12/25/2026']), isFalse);
  });

  test('asks when the order is not clear', () {
    expect(CsvDates.isDayFirst(['05/05/2026', '05/06/2026']), isNull);
    expect(CsvDates.firstUnclear(['05/05/2026', '05/06/2026']), '05/06/2026');
    expect(CsvDates.isDayFirst(['25/12/2026', '12/25/2026']), isNull);
  });

  test("doesn't ask when the order makes no difference", () {
    expect(CsvDates.isDayFirst(['05/05/2026']), isTrue);
    expect(CsvDates.isDayFirst(['2026-06-05', 'Jun 5, 2026', '']), isTrue);
  });

  test('reads day first and month first', () {
    expect(parse('25/12/2026'), DateTime(2026, 12, 25));
    expect(parse('05/06/2026'), DateTime(2026, 6, 5));
    expect(parse('05/06/2026', dayFirst: false), DateTime(2026, 5, 6));
    expect(parse('5-6-26'), DateTime(2026, 6, 5));
    expect(parse('25.12.2026'), DateTime(2026, 12, 25));
  });

  test('refuses dates that do not exist', () {
    expect(parse('25/12/2026', dayFirst: false), isNull);
    expect(parse('31/02/2026'), isNull);
    expect(parse('2026/25/12'), isNull);
    expect(parse('hello'), isNull);
  });

  test('keeps the time', () {
    expect(parse('25/12/2026 10:30'), DateTime(2026, 12, 25, 10, 30));
    expect(parse('25/12/2026, 10:30:15'), DateTime(2026, 12, 25, 10, 30, 15));
    expect(parse('25/12/2026 1:05 PM'), DateTime(2026, 12, 25, 13, 5));
    expect(parse('25/12/2026 12:05 am'), DateTime(2026, 12, 25, 0, 5));
    expect(parse('10:30:00 25/12/2026'), DateTime(2026, 12, 25, 10, 30));
    expect(parse('2026/12/25 10:30'), DateTime(2026, 12, 25, 10, 30));
    expect(parse('25/12/2026 25:00'), isNull);
    expect(parse('05/06/2026 10:30 IST'), DateTime(2026, 6, 5, 10, 30));
    expect(CsvDates.isDayFirst(['25/12/2026 10:30 IST']), isTrue);
  });

  test('reads dates with a month name', () {
    expect(parse('Dec 25, 2026'), DateTime(2026, 12, 25));
    expect(parse('Dec 25, 2026 10:30:00'), DateTime(2026, 12, 25, 10, 30));
    expect(parse('25 Dec 2026'), DateTime(2026, 12, 25));
    expect(parse('25-Dec-2026'), DateTime(2026, 12, 25));
  });
}
