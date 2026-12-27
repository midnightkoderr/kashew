// Reads an amount from text such as a CSV cell or the clipboard.
//
// With both a point and a comma, the last one is the decimal separator
// (1,50,000.00 and 1.234,56). With only one of them, `decimalSeparator` (from
// the app's number format) decides; the other one is a decimal separator too
// unless it groups thousands (12,50 but 1,234).
//
// Negative when there is a minus before the number or right after it, when the
// number is in brackets, or when it is marked as a debit: (500.00), 500.00 Dr
double? parseAmountText(String input, {required String decimalSeparator}) {
  // A point after a letter belongs to the word before it, as in Rs.500
  Match? match =
      RegExp(r"(?:\d|(?<![A-Za-z])[.,](?=\d))(?:[\d.,'’]|[ \u00a0\u202f](?=\d{3}(?!\d)))*")
          .firstMatch(input);
  if (match == null) return null;

  String number = match
      .group(0)!
      .replaceAll(RegExp(r"['’ \u00a0\u202f]"), "")
      .replaceAll(RegExp(r"[.,]+$"), "");
  String? decimal = _findDecimalSeparator(number, decimalSeparator);
  String grouping = decimal == "," ? "." : ",";
  number = decimal == null
      ? number.replaceAll(RegExp(r"[.,]"), "")
      : number.replaceAll(grouping, "").replaceAll(decimal, ".");
  double? amount =
      double.tryParse(number.startsWith(".") ? "0" + number : number);
  if (amount == null) return null;

  String before = input.substring(0, match.start);
  String after = input.substring(match.end).trim();
  bool isNegative = _minus.hasMatch(before) ||
      _minus.stringMatch(after) == after && after != "" ||
      before.contains("(") && after.startsWith(")") ||
      RegExp(r"^dr\b", caseSensitive: false).hasMatch(after);
  return isNegative && amount != 0 ? amount * -1 : amount;
}

// The different characters used as a minus
final RegExp _minus = RegExp("[-‐‑‒–—―−⁃]");

// Null when the number has no decimals
String? _findDecimalSeparator(String number, String preferred) {
  int points = ".".allMatches(number).length;
  int commas = ",".allMatches(number).length;
  if (points > 0 && commas > 0) {
    String last =
        number.lastIndexOf(".") > number.lastIndexOf(",") ? "." : ",";
    return (last == "." ? points : commas) == 1 ? last : null;
  }
  if (points + commas != 1) return null;
  String separator = points == 1 ? "." : ",";
  if (separator == preferred) return separator;
  bool groupsThousands = RegExp(r"^[1-9]\d{0,2}[.,]\d{3}$").hasMatch(number);
  return groupsThousands ? null : separator;
}
