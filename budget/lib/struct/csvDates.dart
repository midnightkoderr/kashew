import 'package:intl/intl.dart';

// Reads the dates of an imported CSV. Dates such as 05/06/2026 can mean 5 June
// or 6 May, so the order is worked out from the whole column, not per row.
class CsvDates {
  static const String _time =
      r"(\d{1,2}):(\d{2})(?::(\d{2}))?(?:\.\d+)?(?:\s*([AaPp])\.?[Mm]\.?)?";
  static const String _separator = r"\s*[/.\-]\s*";

  // 25/12/2026, 25-12-26, 25.12.2026 10:30
  static final RegExp _yearLast = RegExp("^(\\d{1,2})$_separator(\\d{1,2})"
      "$_separator(\\d{4}|\\d{2})(?:[,\\s]+$_time)?\$");
  // 10:30 25/12/2026
  static final RegExp _timeFirst = RegExp("^$_time\\s+(\\d{1,2})$_separator"
      "(\\d{1,2})$_separator(\\d{4}|\\d{2})\$");
  // 2026/12/25 10:30
  static final RegExp _yearFirst = RegExp("^(\\d{4})$_separator(\\d{1,2})"
      "$_separator(\\d{1,2})(?:[,\\s]+$_time)?\$");

  // The same as _yearLast and _timeFirst, whatever follows
  static final RegExp _start = RegExp("^(?:$_time\\s+)?(\\d{1,2})$_separator"
      "(\\d{1,2})$_separator(?:\\d{4}|\\d{2})(?!\\d)");

  // Whether the day comes before the month. Null when the dates don't show it
  // (or contradict each other), so the user has to say.
  static bool? isDayFirst(Iterable<String> dates) {
    bool dayFirst = false;
    bool monthFirst = false;
    bool unclear = false;
    for (String date in dates) {
      (int, int)? numbers = _firstTwoNumbers(date);
      if (numbers == null) continue;
      if (numbers.$1 > 12)
        dayFirst = true;
      else if (numbers.$2 > 12)
        monthFirst = true;
      else if (numbers.$1 != numbers.$2) unclear = true;
    }
    if (dayFirst && monthFirst) return null;
    if (dayFirst || monthFirst) return dayFirst;
    return unclear ? null : true;
  }

  // The first date that reads differently depending on the order
  static String? firstUnclear(Iterable<String> dates) {
    for (String date in dates) {
      (int, int)? numbers = _firstTwoNumbers(date);
      if (numbers != null &&
          numbers.$1 <= 12 &&
          numbers.$2 <= 12 &&
          numbers.$1 != numbers.$2) return date;
    }
    return null;
  }

  static (int, int)? _firstTwoNumbers(String date) {
    Match? match = _start.firstMatch(date.trim());
    if (match == null) return null;
    return (int.parse(match.group(5)!), int.parse(match.group(6)!));
  }

  // Null when the text is not a date, or a date that doesn't exist
  static DateTime? parse(
    String text, {
    required bool dayFirst,
    required List<String> formats,
    String? locale,
  }) {
    text = text.trim();
    Match? match = _yearLast.firstMatch(text);
    if (match != null) {
      return _create(match.group(3)!, match.group(dayFirst ? 2 : 1)!,
          match.group(dayFirst ? 1 : 2)!, match, 4);
    }
    match = _timeFirst.firstMatch(text);
    if (match != null) {
      return _create(match.group(7)!, match.group(dayFirst ? 6 : 5)!,
          match.group(dayFirst ? 5 : 6)!, match, 1);
    }
    match = _yearFirst.firstMatch(text);
    if (match != null) {
      return _create(
          match.group(1)!, match.group(2)!, match.group(3)!, match, 4);
    }
    for (String format in formats) {
      DateTime? date = _parseStrict(text, format, locale);
      if (date != null) return date;
    }
    // Something may follow the date, such as a time zone: try without it
    int lastSpace = text.lastIndexOf(" ");
    if (lastSpace <= 0) return null;
    return parse(text.substring(0, lastSpace),
        dayFirst: dayFirst, formats: formats, locale: locale);
  }

  // parseStrict refuses values out of range, where parse would turn month 25
  // into a date in a later year
  static DateTime? _parseStrict(String text, String format, String? locale) {
    try {
      DateTime date = DateFormat(format, locale).parseStrict(text);
      return date.year < 1500 ? null : date;
    } catch (e) {
      return null;
    }
  }

  // The time is in four groups starting at `timeGroup`
  static DateTime? _create(
      String yearText, String monthText, String dayText, Match match,
      int timeGroup) {
    int year = int.parse(yearText);
    if (yearText.length == 2) year += 2000;
    int month = int.parse(monthText);
    int day = int.parse(dayText);
    int hour = int.parse(match.group(timeGroup) ?? "0");
    int minute = int.parse(match.group(timeGroup + 1) ?? "0");
    int second = int.parse(match.group(timeGroup + 2) ?? "0");
    String? half = match.group(timeGroup + 3)?.toLowerCase();
    if (half != null) {
      if (hour < 1 || hour > 12) return null;
      hour = hour % 12 + (half == "p" ? 12 : 0);
    }
    if (hour > 23 || minute > 59 || second > 59) return null;
    DateTime date = DateTime(year, month, day, hour, minute, second);
    bool exists = date.month == month && date.day == day;
    return exists && year >= 1500 ? date : null;
  }
}
