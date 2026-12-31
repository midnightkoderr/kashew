// Finds out what the columns of an imported CSV mean, and fills in what a bank
// statement doesn't have. The names are general, not those of a single bank.
class CsvColumns {
  static const List<String> date = [
    "formatteddate", // For the Google Sheet template
    "date",
    "date created",
    "datecreated",
    "transaction date",
    "txn date",
    "posting date",
    "value date",
  ];
  static const List<String> title = [
    "title",
    "name",
    "description",
    "narration",
    "particulars",
    "details",
  ];
  static const List<String> withdrawals = [
    "withdrawal",
    "withdrawals",
    "withdrawal amt",
    "withdrawal amount",
    "debit",
    "debits",
    "debit amt",
    "debit amount",
    "paid out",
  ];
  static const List<String> deposits = [
    "deposit",
    "deposits",
    "deposit amt",
    "deposit amount",
    "credit",
    "credits",
    "credit amt",
    "credit amount",
    "paid in",
  ];
  static const List<String> _direction = [
    "transaction type",
    "type",
    "dr cr",
    "cr dr",
    "debit credit",
  ];

  static final RegExp _inBrackets = RegExp(r"\([^)]*\)");
  static final RegExp _separators = RegExp(r"[^\p{L}\p{M}\p{N}]+", unicode: true);

  // "Withdrawal Amt. (INR)" becomes "withdrawal amt"
  static String normalize(String text) => text
      .toLowerCase()
      .replaceAll(_inBrackets, " ")
      .replaceAll(_separators, " ")
      .trim();

  // The column that says debit or credit, or null
  static int? directionIndex(List<String> headers) {
    int index = headers
        .indexWhere((header) => _direction.contains(normalize(header)));
    return index == -1 ? null : index;
  }

  // Makes the amount negative for a debit, and positive for a credit
  static double applyDirection(double amount, String direction) {
    switch (normalize(direction)) {
      case "debit":
      case "dr":
        return amount.abs() * -1;
      case "credit":
      case "cr":
        return amount.abs();
      default:
        return amount;
    }
  }

  // The amount of a row with separate columns for money out and money in. Null
  // when both are empty
  static double? fromTwoColumns({double? withdrawal, double? deposit}) {
    double amount = (deposit ?? 0).abs() - (withdrawal ?? 0).abs();
    return amount == 0 ? null : amount;
  }

  // Finds a title that was used before in the text of a bank statement, such as
  // "Zomato" in "UPI-ZOMATO-1234@bank". The longest one says the most. Returns
  // its index in `savedTitles`, or null
  static int? findSavedTitle(String text, List<String> savedTitles) {
    String words = " " + _words(text) + " ";
    int? best;
    int bestLength = 2; // Shorter titles are found by accident
    for (int i = 0; i < savedTitles.length; i++) {
      String title = _words(savedTitles[i]);
      if (title.length > bestLength && words.contains(" " + title + " ")) {
        best = i;
        bestLength = title.length;
      }
    }
    return best;
  }

  static String _words(String text) =>
      text.toLowerCase().replaceAll(_separators, " ").trim();
}
