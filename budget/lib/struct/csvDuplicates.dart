// Finds CSV rows that are already in the app, so importing the same file twice,
// or a file that overlaps an earlier import, doesn't add the same transactions
// again.
//
// A row is a duplicate of a saved transaction when both are in the same
// account, at the same minute, for the same amount (to the cent) and with the
// same title (ignoring case and spaces at the ends). The time is compared to
// the minute because CSV files often have no seconds.
//
// Matching counts: if the app has one such transaction and the file has two,
// one row is skipped and the other is imported, because two identical
// purchases are possible.

class CsvDuplicates {
  static String key({
    required String walletFk,
    required DateTime date,
    required double amount,
    required String name,
  }) {
    return [
      walletFk,
      DateTime(date.year, date.month, date.day, date.hour, date.minute)
          .toIso8601String(),
      (amount * 100).round().toString(),
      name.trim().toLowerCase(),
    ].join("\u0000");
  }

  // The indexes of the candidate keys to import, in order. Each saved key can
  // stand in for one candidate only.
  static List<int> indexesToImport(
      Iterable<String> savedKeys, List<String> candidateKeys) {
    Map<String, int> savedCounts = {};
    for (String key in savedKeys) {
      savedCounts[key] = (savedCounts[key] ?? 0) + 1;
    }
    List<int> result = [];
    for (int i = 0; i < candidateKeys.length; i++) {
      int count = savedCounts[candidateKeys[i]] ?? 0;
      if (count > 0) {
        savedCounts[candidateKeys[i]] = count - 1;
      } else {
        result.add(i);
      }
    }
    return result;
  }
}
