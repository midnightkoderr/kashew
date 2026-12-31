part of 'tables.dart';

// Budgets, and which transactions belong to them.
extension BudgetQueries on FinanceDatabase {
  // watch all budgets that have been created
  Stream<List<Budget>> watchAllBudgets({
    String? searchFor,
    int? limit,
    int? offset,
    bool hideArchived = false,
    bool archivedLast = false,
  }) {
    return (select(budgets)
          ..where((b) =>
              (hideArchived == true
                  ? b.archived.equals(false)
                  : Constant(true)) &
              (searchFor == null
                  ? Constant(true)
                  : b.name
                      .collate(Collate.noCase)
                      .like("%" + (searchFor) + "%")))
          ..orderBy([
            if (archivedLast) (b) => OrderingTerm.asc(b.archived),
            (b) => OrderingTerm.asc(b.order)
          ])
          ..limit(limit ?? DEFAULT_LIMIT, offset: offset ?? DEFAULT_OFFSET))
        .watch();
  }

  Stream<List<Budget>> watchAllAddableBudgets({bool archivedLast = true}) {
    return (select(budgets)
          ..where((b) => (b.sharedKey.isNotNull() |
              (b.addedTransactionsOnly.equals(true) & b.sharedKey.isNull())))
          ..orderBy([
            if (archivedLast) (b) => OrderingTerm.asc(b.archived),
            (b) => OrderingTerm.asc(b.order)
          ]))
        .watch();
  }

  Stream<List<Budget>> watchAllNonAddableBudgets() {
    return (select(budgets)
          ..where((b) => (b.addedTransactionsOnly.equals(false)))
          ..orderBy([(c) => OrderingTerm.asc(c.order)]))
        .watch();
  }

  Stream<List<Budget>> watchAllExcludedTransactionsBudgetsInUse() {
    return customSelect(
      "SELECT DISTINCT budgets.* FROM transactions INNER JOIN budgets ON transactions.budget_fks_exclude LIKE '%' || budgets.budget_pk || '%'",
      readsFrom: {transactions, budgets},
    ).watch().map((rows) {
      return rows.map((row) => budgets.map(row.data)).toList();
    });
  }

  Future<List<Budget>> getAllBudgets() {
    return (select(budgets)
          ..orderBy([(c) => OrderingTerm.asc(c.order)]))
        .get();
  }

  // watch all budgets that have been created that are pinned
  (Stream<List<Budget>>, Future<List<Budget>>) getAllPinnedBudgets(
      {int? limit, int? offset}) {
    final query = (select(budgets)
      ..where((tbl) => tbl.pinned.equals(true))
      ..orderBy([(b) => OrderingTerm.asc(b.order)])
      ..limit(limit ?? DEFAULT_LIMIT, offset: offset ?? DEFAULT_OFFSET));
    return (query.watch(), query.get());
  }

  Future<List<Budget>> getAllBudgetsAddedTransactionsOnly() {
    return (select(budgets)
          ..where((b) =>
              (b.addedTransactionsOnly.equals(true) & b.sharedKey.isNull()))
          ..orderBy([(c) => OrderingTerm.asc(c.order)]))
        .get();
  }

  Stream<Budget> getBudget(String budgetPk) {
    return (select(budgets)..where((b) => b.budgetPk.equals(budgetPk)))
        .watchSingle();
  }

  // get budget given key
  Future<Budget> getBudgetInstance(String budgetPk) {
    return (select(budgets)..where((t) => t.budgetPk.equals(budgetPk)))
        .getSingle();
  }

  Future<Budget> getBudgetFromRowId(int rowId) {
    return (select(budgets)..where((t) => t.rowId.equals(rowId))).getSingle();
  }

  Future<int> getAmountOfBudgets() async {
    return (await select(budgets).get()).length;
  }

  Future<int> createOrUpdateBudget(Budget budget, {bool insert = false}) async {
    budget = limitBudgetPeriod(budget);

    double maxAmount = 999999999999;
    if (budget.amount >= maxAmount) budget = budget.copyWith(amount: maxAmount);

    budget = budget.copyWith(name: budget.name.trim());
    // print(budget);

    budget = budget.copyWith(dateTimeModified: Value(DateTime.now()));
    BudgetsCompanion companionToInsert = budget.toCompanion(true);

    if (insert) {
      // Use auto incremented ID when inserting
      companionToInsert = companionToInsert.copyWith(budgetPk: Value.absent());

      // If homepage section disabled and user added a budget, enable homepage section
      // if (appStateSettings["showPinnedBudgets"] == false &&
      //     budget.pinned == true) {
      //   int amountBudgets = (await getAllBudgets()).length;
      //   if (amountBudgets <= 0) {
      //     await updateSettings("showPinnedBudgets", true,
      //         updateGlobalState: false, pagesNeedingRefresh: [0]);
      //     await updateSettings("showPinnedBudgetsFullScreen", true,
      //         updateGlobalState: false, pagesNeedingRefresh: [0]);
      //   }
      // }
    }

    return into(budgets)
        .insert((companionToInsert), mode: InsertMode.insertOrReplace);
  }

  Budget limitBudgetPeriod(Budget budget) {
    int maxTimePeriodYears = 10;
    int maxTimePeriodMonths = 100;
    int maxTimePeriodWeeks = 500;
    int maxTimePeriodDays = 1000;
    if (budget.reoccurrence == BudgetReoccurence.yearly &&
        budget.periodLength >= maxTimePeriodYears)
      budget = budget.copyWith(periodLength: maxTimePeriodYears);
    else if (budget.reoccurrence == BudgetReoccurence.monthly &&
        budget.periodLength >= maxTimePeriodMonths)
      budget = budget.copyWith(periodLength: maxTimePeriodMonths);
    else if (budget.reoccurrence == BudgetReoccurence.weekly &&
        budget.periodLength >= maxTimePeriodWeeks)
      budget = budget.copyWith(periodLength: maxTimePeriodWeeks);
    else if (budget.reoccurrence == BudgetReoccurence.daily &&
        budget.periodLength >= maxTimePeriodDays)
      budget = budget.copyWith(periodLength: maxTimePeriodDays);

    if (budget.periodLength <= 0) budget = budget.copyWith(periodLength: 1);

    budget = budget.copyWith(
      startDate: budget.startDate.justDay(),
    );
    return budget;
  }

  Future moveBudget(String budgetPk, int newPosition, int oldPosition) async {
    List<Budget> budgetsList = await (select(budgets)
          ..orderBy([(b) => OrderingTerm.asc(b.order)]))
        .get();

    await batch((batch) {
      if (newPosition > oldPosition) {
        for (Budget budget in budgetsList) {
          batch.update(
            budgets,
            BudgetsCompanion(
              order: Value(budget.order - 1),
              dateTimeModified: Value(DateTime.now()),
            ),
            where: (b) =>
                b.budgetPk.equals(budget.budgetPk) &
                b.order.isBiggerOrEqualValue(oldPosition) &
                b.order.isSmallerOrEqualValue(newPosition),
          );
        }
      } else {
        for (Budget budget in budgetsList) {
          batch.update(
            budgets,
            BudgetsCompanion(
              order: Value(budget.order + 1),
              dateTimeModified: Value(DateTime.now()),
            ),
            where: (b) =>
                b.budgetPk.equals(budget.budgetPk) &
                b.order.isBiggerOrEqualValue(newPosition) &
                b.order.isSmallerOrEqualValue(oldPosition),
          );
        }
      }
      batch.update(
        budgets,
        BudgetsCompanion(
          order: Value(newPosition),
          dateTimeModified: Value(DateTime.now()),
        ),
        where: (b) => b.budgetPk.equals(budgetPk),
      );
    });
  }

  Future<bool> shiftBudgets(int direction, int pastIndexIncluding) async {
    List<Budget> budgetsList = await (select(budgets)
          ..orderBy([(b) => OrderingTerm.asc(b.order)]))
        .get();
    if (direction == -1 || direction == 1) {
      for (Budget budget in budgetsList) {
        await (update(budgets)
              ..where(
                (b) =>
                    b.order.isBiggerOrEqualValue(pastIndexIncluding) &
                    b.budgetPk.equals(budget.budgetPk),
              ))
            .write(
          BudgetsCompanion(
            order: Value(budget.order + direction),
            dateTimeModified: Value(DateTime.now()),
          ),
        );
      }
    } else {
      return false;
    }
    return true;
  }

  Future<bool> fixOrderBudgets() async {
    List<Budget> budgetsList = await (select(budgets)
          ..orderBy([(t) => OrderingTerm.asc(t.order)]))
        .get();
    bool requiresUpdate = false;
    for (int i = 0; i < budgetsList.length; i++) {
      if (budgetsList[i].order != i && requiresUpdate == false)
        requiresUpdate = true;
      budgetsList[i] = budgetsList[i].copyWith(
        order: i,
        // Don't update the dateTimeModified, opening the page will cause them all to have a new dateTimeModified... when something was actually not modified
        // dateTimeModified: Value(DateTime.now()),
      );
    }
    if (requiresUpdate) {
      print("Fixing order for budgets");
      await batch((batch) {
        batch.insertAll(budgets, budgetsList, mode: InsertMode.replace);
      });
    }
    return true;
  }

  // delete budget given key
  Future<int> deleteBudget(context, Budget budget) async {
    if (budget.addedTransactionsOnly) {
      // Clear the budget the transactions are added to
      List<Transaction> transactionsAddedToThisBudget =
          await getAllTransactionsBelongingToSharedBudget(budget.budgetPk);
      await moveTransactionsToBudget(transactionsAddedToThisBudget, null);
    }

    List<Transaction> transactionsExcludedFromThisBudget =
        await getAllTransactionsBelongingToExcludedBudget(budget.budgetPk);
    await clearExcludeTransactions(
        transactionsExcludedFromThisBudget, budget.budgetPk);

    if (appStateSettings["lineGraphDisplayType"] ==
            LineGraphDisplay.Budget.index &&
        appStateSettings["lineGraphReferenceBudgetPk"] == budget.budgetPk) {
      updateSettings(
        "lineGraphDisplayType",
        LineGraphDisplay.Default30Days.index,
        pagesNeedingRefresh: [0],
        updateGlobalState: false,
      );
    }

    await shiftBudgets(-1, budget.order);
    await deleteCategoryBudgetLimitsInBudget(budget.budgetPk);
    await createDeleteLog(DeleteLogType.Budget, budget.budgetPk);
    return (delete(budgets)..where((b) => b.budgetPk.equals(budget.budgetPk)))
        .go();
  }

  Future forceDeleteBudgets(List<String> budgetPks) async {
    return (delete(budgets)..where((t) => t.budgetPk.isIn(budgetPks))).go();
  }

  Future<List<Transaction>> getAllTransactionsBelongingToSharedBudget(
      String budgetPk) {
    return (select(transactions)
          ..where((tbl) {
            return tbl.sharedReferenceBudgetPk.equals(budgetPk);
            // & tbl.paid.equals(true);
          })
          ..orderBy([(t) => OrderingTerm.desc(t.dateCreated)]))
        .get();
  }

  Future<List<Transaction>> getAllTransactionsBelongingToExcludedBudget(
      String budgetPk) {
    return (select(transactions)
          ..where((tbl) {
            return tbl.budgetFksExclude.contains(budgetPk);
          }))
        .get();
  }

  // Returns the number of updates transactions
  Future<int> moveTransactionsToBudget(
      List<Transaction> transactionsToMove, String? addedBudgetPk) async {
    List<Transaction> allTransactionsToUpdate = [];
    for (Transaction transaction in transactionsToMove) {
      // if (addedBudgetPk == null ||
      //     canAddToBudget(transaction.income, transaction.type)) {
      allTransactionsToUpdate.add(transaction.copyWith(
        sharedReferenceBudgetPk: Value(addedBudgetPk),
        dateTimeModified: Value(DateTime.now()),
      ));
    }
    await updateBatchTransactionsOnly(allTransactionsToUpdate);
    return allTransactionsToUpdate.length;
  }

  // Returns the number of updates transactions
  Future<int> clearExcludeTransactions(List<Transaction> transactionsToMove,
      String? excludedBudgetPkToClear) async {
    List<Transaction> allTransactionsToUpdate = [];
    for (Transaction transaction in transactionsToMove) {
      List<String> budgetFksExclude = transaction.budgetFksExclude ?? [];
      budgetFksExclude.remove(excludedBudgetPkToClear);
      allTransactionsToUpdate.add(transaction.copyWith(
        budgetFksExclude:
            Value(budgetFksExclude.isEmpty ? null : budgetFksExclude),
        dateTimeModified: Value(DateTime.now()),
      ));
    }
    await updateBatchTransactionsOnly(allTransactionsToUpdate);
    return allTransactionsToUpdate.length;
  }

  Future<int?> getTotalCountOfTransactionsInBudget(String budgetPk) async {
    final totalCount = transactions.transactionPk.count();
    final query = selectOnly(transactions)
      ..where(transactions.sharedReferenceBudgetPk.equals(budgetPk))
      ..addColumns([totalCount]);
    final result = await query.map((row) => row.read(totalCount)).getSingle();
    return result;
  }

  Stream<double?> watchTotalOfBudget({
    required AllWallets allWallets,
    required DateTime start,
    required DateTime end,
    required List<String>? categoryFks,
    required List<String>? categoryFksExclude,
    required List<BudgetTransactionFilters>? budgetTransactionFilters,
    required List<String>? memberTransactionFilters,
    String? member,
    String? onlyShowTransactionsBelongingToBudgetPk,
    Budget? budget,
    bool allTime = false,
    List<String>? walletPks,
    bool? isIncome = null,
    bool followCustomPeriodCycle = false,
    String? mainCategoryPkIfSubCategories,
    String cycleSettingsExtension = "",
    SearchFilters? searchFilters,
    DateTimeRange? forcedDateTimeRange,
    bool paidOnly = true,
  }) {
    DateTime startDate = start.justDay();
    DateTime endDate = end.justDay();
    // we have to convert currencies to account for all wallets
    List<Stream<double?>> mergedStreams = [];
    for (TransactionWallet wallet in allWallets.list) {
      if (walletPks != null && walletPks.contains(wallet.walletPk) == false)
        continue;
      final totalAmt = transactions.amount.sum(
          filter: paidOnly == true
              ? transactions.paid.equals(true)
              : Constant(true));
      final query = selectOnly(transactions)
        ..addColumns([totalAmt])
        // This query should match that of the one below!
        // watchTotalSpentInEachCategoryInTimeRangeFromCategories
        // If you make changes to this, make changes here: watchTotalSpentInEachCategoryInTimeRangeFromCategories
        ..where(onlyShowIfFollowsSearchFilters(
              transactions,
              searchFilters,
              joinedWithSubcategoriesTable: null,
              joinedWithCategories: false,
              joinedWithBudgets: false,
              joinedWithObjectives: false,
              joinedWithObjectiveLoans: null,
            ) &
            onlyShowBasedOnTimeRange(transactions, startDate, endDate, budget,
                allTime: allTime) &
            isInCategory(transactions, categoryFks, categoryFksExclude) &
            onlyShowBasedOnWalletFks(transactions, budget?.walletFks) &
            onlyShowIfNotBalanceCorrection(transactions, isIncome) &
            onlyShowIfFollowCustomPeriodCycle(
              transactions,
              followCustomPeriodCycle,
              cycleSettingsExtension: cycleSettingsExtension,
              forcedDateTimeRange: forcedDateTimeRange,
            ) &
            // evaluateIfNull(tbl.income.equals(income ?? false), income, true) &
            transactions.walletFk.equals(wallet.walletPk) &
            onlyShowIfFollowsFilters(transactions,
                budget: budget,
                budgetTransactionFilters: budgetTransactionFilters,
                memberTransactionFilters: memberTransactionFilters) &
            onlyShowIfMember(transactions, member) &
            onlyShowBasedOnIncome(transactions, isIncome) &
            onlyShowIfNotExcludedFromBudget(transactions, budget?.budgetPk) &
            onlyShowIfCertainBudget(
                transactions, onlyShowTransactionsBelongingToBudgetPk) &
            (mainCategoryPkIfSubCategories == null
                ? Constant(true)
                : transactions.categoryFk
                    .equals(mainCategoryPkIfSubCategories)));
      mergedStreams.add(query
          .map((row) =>
              (row.read(totalAmt) ?? 0) *
              (amountRatioToPrimaryCurrency(allWallets, wallet.currency)))
          .watchSingle());
    }
    return totalDoubleStream(mergedStreams);
  }
}
