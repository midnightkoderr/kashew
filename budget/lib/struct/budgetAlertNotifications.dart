import 'dart:async';

import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/amountPrivacy.dart';
import 'package:budget/struct/budgetAlerts.dart';
import 'package:budget/struct/budgetCarryOver.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/notificationsGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

StreamSubscription? _changes;
Timer? _wait;
bool _checking = false;
bool _checkAgain = false;

// Looks at the budgets now, and each time a transaction or a budget changes
void startBudgetAlerts() {
  if (kIsWeb) return;
  _changes?.cancel();
  _changes = database
      .tableUpdates(TableUpdateQuery.onAllTables(
          [database.transactions, database.budgets]))
      .listen((_) => _checkSoon());
  _checkSoon();
}

// Several changes in a row, such as an import, are checked once
void _checkSoon() {
  _wait?.cancel();
  _wait = Timer(Duration(seconds: 2), checkBudgetAlerts);
}

Future<void> checkBudgetAlerts() async {
  if (appStateSettings["budgetAlerts"] != true) return;
  if (_checking) {
    _checkAgain = true;
    return;
  }
  _checking = true;
  try {
    do {
      _checkAgain = false;
      await _check();
    } while (_checkAgain);
  } catch (e) {
    print("Could not check the budgets for alerts: " + e.toString());
  } finally {
    _checking = false;
  }
}

Future<void> _check() async {
  DateTime now = DateTime.now();
  AllWallets allWallets = await database.watchAllWalletsIndexed().first;
  Map<String, ({int periodStart, int level})> current = {};
  Map<String, ({Budget budget, double spent, double limit})> details = {};
  for (Budget budget in await database.getAllBudgets()) {
    if (budget.income || budget.archived || isBudgetCompleted(budget)) continue;
    DateTimeRange range = getBudgetDate(budget, now);
    if (range.start.isAfter(now)) continue;
    double spent =
        await BudgetCarryOver.spentInPeriod(budget, range, allWallets);
    double limit = budgetAmountToPrimaryCurrency(allWallets, budget) +
        await BudgetCarryOver.instance.loadCarryFor(budget, now);
    current[budget.budgetPk] = (
      periodStart: range.start.millisecondsSinceEpoch,
      level: BudgetAlerts.levelFor(spent: spent, limit: limit),
    );
    details[budget.budgetPk] = (budget: budget, spent: spent, limit: limit);
  }

  dynamic previous = appStateSettings["budgetAlertsSent"];
  final result = BudgetAlerts.compare(
    previous: previous is Map ? Map<String, dynamic>.from(previous) : null,
    current: current,
  );
  if (previous is! Map || !mapEquals(previous, result.remembered)) {
    // Saved first: a notification that fails must not come back forever
    await updateSettings("budgetAlertsSent", result.remembered,
        updateGlobalState: false);
  }
  for (String budgetPk in result.toAlert) {
    final budget = details[budgetPk]!;
    await _notify(allWallets, budget.budget, budget.spent, budget.limit);
  }
}

Future<void> _notify(
    AllWallets allWallets, Budget budget, double spent, double limit) async {
  // Rounded down, so 99.6% isn't reported as everything
  String percent = "${(spent / limit * 100 + 0.000001).floor()}%";
  bool isOver = (spent * 100).round() > (limit * 100).round();
  String title = isOver
      ? "budget-alert-over".tr(namedArgs: {"budget": budget.name})
      : "budget-alert-spent"
          .tr(namedArgs: {"budget": budget.name, "percent": percent});
  // The notification can be read on the lock screen
  String? body = AmountPrivacy.isOn(appStateSettings["hideAmounts"])
      ? null
      : convertToMoney(allWallets, spent, alwaysShow: true) +
          " / " +
          convertToMoney(allWallets, limit, alwaysShow: true);
  await flutterLocalNotificationsPlugin.show(
    // Notifications with the same number are told apart by their tag
    50,
    title,
    body,
    NotificationDetails(
      android: AndroidNotificationDetails(
        'budgetAlerts',
        'Budget Alerts',
        importance: Importance.high,
        priority: Priority.high,
        tag: budget.budgetPk,
      ),
      iOS: DarwinNotificationDetails(threadIdentifier: 'budgetAlerts'),
    ),
    payload: "openBudget?budgetPk=" + budget.budgetPk,
  );
}
