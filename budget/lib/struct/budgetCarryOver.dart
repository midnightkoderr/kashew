import 'dart:async';
import 'dart:math';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/budgetPage.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/material.dart';

// Carry-over budgets: when switched on for a repeating expense budget, money that
// was not spent in a period is added to the next period. Only unspent money carries;
// overspending never lowers the next period. Carrying starts with the period the
// switch was turned on in, so nothing is added retroactively.
//
// The switch is stored in the app settings ("budgetCarryOver": {budgetPk: startMs}),
// so there is no database change. Amounts are in the primary currency.
class BudgetCarryOver extends ChangeNotifier {
  BudgetCarryOver._();
  static final BudgetCarryOver instance = BudgetCarryOver._();

  // Money left over after a run of periods, oldest first. Each period has the same
  // limit, plus what was left from the one before. Only unspent money carries:
  // a period that goes over its limit starts the next one from zero, never negative.
  static double carryAfter(double limit, List<double> spentPerPeriod) {
    double carry = 0;
    for (double spent in spentPerPeriod) {
      carry = max(0, limit + carry - spent);
    }
    return carry;
  }

  final Map<String, double> _cache = {};
  final Set<String> _loading = {};
  // The amounts in the cache that still count. Others are shown until they are
  // worked out again, so the budget doesn't jump
  final Set<String> _upToDate = {};
  int _changeNumber = 0;
  StreamSubscription? _changes;

  // Earlier periods can change too
  void _watchChanges() {
    _changes ??= database
        .tableUpdates(TableUpdateQuery.onAllTables(
            [database.transactions, database.budgets, database.wallets]))
        .listen((_) => _refresh());
  }

  void _refresh() {
    _changeNumber++;
    _upToDate.clear();
    notifyListeners();
  }

  static Map<String, dynamic> get _settings =>
      Map<String, dynamic>.from(appStateSettings["budgetCarryOver"] ?? {});

  static bool canCarryOver(Budget budget) =>
      budget.income == false &&
      budget.reoccurrence != null &&
      budget.reoccurrence != BudgetReoccurence.custom;

  static bool isEnabled(Budget budget) =>
      canCarryOver(budget) && _settings.containsKey(budget.budgetPk);

  static Future<void> setEnabled(Budget budget, bool enabled) async {
    Map<String, dynamic> settings = _settings;
    if (enabled) {
      settings[budget.budgetPk] = DateTime.now().millisecondsSinceEpoch;
    } else {
      settings.remove(budget.budgetPk);
    }
    await updateSettings("budgetCarryOver", settings,
        updateGlobalState: false);
    instance._cache.clear();
    instance._refresh();
  }

  // Unspent amount carried into the period containing `date`, in the primary currency.
  // Returns what is known right now and loads the rest in the background; listeners are
  // told when it is ready.
  double carryFor(Budget budget, DateTime date) {
    if (!isEnabled(budget)) return 0;
    DateTimeRange range = getBudgetDate(budget, date);
    String key = _key(budget, range);
    _watchChanges();
    if (_upToDate.contains(key) == false) _load(budget, range, key);
    return _cache[key] ?? 0;
  }

  String _key(Budget budget, DateTimeRange range) {
    return budget.budgetPk +
        "|" +
        budget.amount.toString() +
        "|" +
        (budget.dateTimeModified?.millisecondsSinceEpoch ?? 0).toString() +
        "|" +
        (_settings[budget.budgetPk] ?? 0).toString() +
        "|" +
        range.start.millisecondsSinceEpoch.toString() +
        // The main currency and the rates
        "|" +
        appStateSettings["selectedWalletPk"].toString() +
        "|" +
        appStateSettings["customCurrencyAmounts"].toString();
  }

  Future<void> _load(Budget budget, DateTimeRange range, String key) async {
    if (!_loading.add(key)) return;
    try {
      int changeNumber;
      do {
        changeNumber = _changeNumber;
        _cache[key] = await _calculate(budget, range);
      } while (changeNumber != _changeNumber);
      _upToDate.add(key);
      notifyListeners();
    } catch (e) {
      print("Could not work out the budget carry-over: " + e.toString());
    } finally {
      _loading.remove(key);
    }
  }

  // The same amount as carryFor, but waits until it is worked out
  Future<double> loadCarryFor(Budget budget, DateTime date) async {
    if (!isEnabled(budget)) return 0;
    return _calculate(budget, getBudgetDate(budget, date));
  }

  Future<double> _calculate(Budget budget, DateTimeRange range) async {
    DateTime since = DateTime.fromMillisecondsSinceEpoch(
        (_settings[budget.budgetPk] as num).toInt());

    // The periods between when carrying started and the one we want, newest first
    List<DateTimeRange> periods = [];
    DateTime cursor = range.start.subtract(Duration(hours: 12));
    for (int i = 0; i < 400; i++) {
      DateTimeRange previous = getBudgetDate(budget, cursor);
      if (previous.end.isBefore(since.justDay())) break;
      periods.add(previous);
      cursor = previous.start.subtract(Duration(hours: 12));
    }

    AllWallets allWallets = await database.watchAllWalletsIndexed().first;
    double limit = budget.amount *
        amountRatioToPrimaryCurrencyGivenPk(allWallets, budget.walletFk);

    List<double> spentPerPeriod = [];
    for (DateTimeRange period in periods.reversed) {
      spentPerPeriod.add(await spentInPeriod(budget, period, allWallets));
    }
    return carryAfter(limit, spentPerPeriod);
  }

  // What was spent (or received, for an income budget), in the primary currency
  static Future<double> spentInPeriod(
      Budget budget, DateTimeRange period, AllWallets allWallets) async {
    double? total = await database
        .watchTotalSpentInTimeRangeFromCategories(
          allWallets: allWallets,
          start: period.start,
          end: period.end,
          categoryFks: budget.categoryFks,
          categoryFksExclude: budget.categoryFksExclude,
          budgetTransactionFilters: budget.budgetTransactionFilters,
          memberTransactionFilters: budget.memberTransactionFilters,
          onlyShowTransactionsBelongingToBudgetPk:
              budget.sharedKey != null || budget.addedTransactionsOnly
                  ? budget.budgetPk
                  : null,
          budget: budget,
        )
        .first;
    return (total ?? 0) * determineBudgetPolarity(budget);
  }
}

// Carry over amount of the period that contains `date`
double budgetCarryOverAmount(Budget budget, DateTime date) =>
    BudgetCarryOver.instance.carryFor(budget, date);
