// Decides when to warn that a budget is almost or completely spent.
// Has no app imports, so it can be tested on its own.
class BudgetAlerts {
  static const List<int> levels = [80, 100];

  // The highest level that was reached, or 0
  static int levelFor({required double spent, required double limit}) {
    if (limit <= 0) return 0;
    int reached = 0;
    for (int level in levels) {
      // Compare in hundredths, 0.1 + 0.2 style leftovers must not matter
      if ((spent * 100).round() >= (limit * level).round()) reached = level;
    }
    return reached;
  }

  // `previous` and the result: {budgetPk: "start of the period|level"}.
  // A budget alerts again in its next period, or when it went back under a
  // level (a transaction was deleted, the limit was raised) and passes it again.
  // Without anything known yet (`previous` is null) nothing is reported, so
  // switching alerts on doesn't warn about everything that is already spent.
  static ({Map<String, String> remembered, List<String> toAlert}) compare({
    required Map<String, dynamic>? previous,
    required Map<String, ({int periodStart, int level})> current,
  }) {
    Map<String, String> remembered = {};
    List<String> toAlert = [];
    current.forEach((budgetPk, now) {
      int before = 0;
      List<String> stored = (previous?[budgetPk] ?? "").toString().split("|");
      if (stored.length == 2 && stored[0] == now.periodStart.toString()) {
        before = int.tryParse(stored[1]) ?? 0;
      }
      if (previous != null && now.level > before) toAlert.add(budgetPk);
      remembered[budgetPk] = "${now.periodStart}|${now.level}";
    });
    return (remembered: remembered, toAlert: toAlert);
  }
}
