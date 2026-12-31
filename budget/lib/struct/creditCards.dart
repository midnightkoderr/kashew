import 'dart:math';

// Money that went out of (negative) or into (positive) a credit card account
class CardEntry {
  const CardEntry({
    required this.transactionPk,
    required this.walletPk,
    required this.amount,
    required this.decimals,
  });
  final String transactionPk;
  final String walletPk;
  final double amount;
  final int decimals;
}

// The transactions made with a credit card that are not paid back yet
class BorrowedTransactions {
  const BorrowedTransactions(this.transactionPks);
  final Set<String> transactionPks;
}

// A credit card is an account whose balance goes below zero: that is what is
// owed. Everything else follows from the balance, so nothing has to be stored.
class CreditCards {
  // Less than the smallest amount of the currency is only a rounding error
  static double _smallest(int decimals) => 0.5 * pow(10, -decimals);

  static double _clean(double amount, int decimals) =>
      amount < _smallest(decimals)
          ? 0
          : double.parse(amount.toStringAsFixed(decimals));

  static double owed(double balance, int decimals) =>
      _clean(-balance, decimals);

  // Paid more than was owed
  static double inCredit(double balance, int decimals) =>
      _clean(balance, decimals);

  // Never below zero, see overLimit
  static double? available(double balance, double? limit, int decimals) =>
      limit == null ? null : _clean(limit + balance, decimals);

  static double overLimit(double balance, double? limit, int decimals) =>
      limit == null ? 0 : _clean(-balance - limit, decimals);

  // Payments clear the oldest purchases first, so what is still owed belongs to
  // the newest ones. A purchase that is only partly paid is still borrowed.
  static Set<String> borrowed(List<CardEntry> newestFirst) {
    final Map<String, double> owedLeft = {};
    for (final entry in newestFirst) {
      owedLeft[entry.walletPk] =
          (owedLeft[entry.walletPk] ?? 0) - entry.amount;
    }
    final Set<String> result = {};
    for (final entry in newestFirst) {
      if (entry.amount >= 0) continue;
      final double left = owedLeft[entry.walletPk]!;
      if (left < _smallest(entry.decimals)) continue;
      result.add(entry.transactionPk);
      owedLeft[entry.walletPk] = left + entry.amount;
    }
    return result;
  }
}
