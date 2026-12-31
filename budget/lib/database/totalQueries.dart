part of 'tables.dart';

// Totals of transactions: spending, net worth, upcoming, and credit and debt.
extension TotalQueries on FinanceDatabase {
  Stream<double?> totalDoubleStream(List<Stream<double?>> mergedStreams) {
    return StreamZip(mergedStreams)
        .map((list) => list.where((x) => x != null))
        .map((list) => list.reduce((acc, val) => (acc ?? 0) + (val ?? 0)));
  }

  Stream<List<CategoryWithTotal>> totalCategoryTotalStream(
      List<Stream<List<CategoryWithTotal>>> mergedStreams) {
    return StreamZip(mergedStreams).map((lists) {
      final Map<String, CategoryWithTotal> categoryTotals = {};
      for (final list in lists) {
        for (final item in list) {
          categoryTotals[item.category.categoryPk] = CategoryWithTotal(
            category: item.category,
            total: item.total +
                (categoryTotals[item.category.categoryPk]?.total ?? 0),
            transactionCount: item.transactionCount +
                (categoryTotals[item.category.categoryPk]?.transactionCount ??
                    0),
            categoryBudgetLimit: item.categoryBudgetLimit,
          );
        }
      }
      List<CategoryWithTotal> categoryWithTotalsSorted = categoryTotals.values
          .toList()
        ..sort((a, b) => b.total.abs().compareTo(a.total.abs()));
      return categoryWithTotalsSorted;
    });
  }

  Stream<TotalWithCount?> totalTotalWithCountStream(
      List<Stream<TotalWithCount?>> mergedStreams) {
    return StreamZip(mergedStreams)
        .map((list) => list.where((x) => x != null))
        .map((list) => list.reduce((acc, val) => TotalWithCount(
            total: (acc?.total ?? 0) + (val?.total ?? 0),
            count: (acc?.count ?? 0) + (val?.count ?? 0))));
  }

  // get the net total of the list of transactions that would come before a start date (i.e. total net at that point in time)
  // Used for net date banner total setting
  Stream<double?> watchTotalNetBeforeStartDateTransactionCategoryWithDay({
    required AllWallets allWallets,
    DateTime? start,
    required DateTime? end,
    String search = "",
    // Search will be ignored... if these params are passed in
    List<String>? categoryFks,
    List<String>? categoryFksExclude,
    List<String> walletFks = const [],
    required List<BudgetTransactionFilters>? budgetTransactionFilters,
    required List<String>? memberTransactionFilters,
    String? member,
    String? onlyShowTransactionsBelongingToBudgetPk,
    SearchFilters? searchFilters,
    int? limit,
    Budget? budget,
  }) {
    final $CategoriesTable subCategories = alias(categories, 'subCategories');
    final $ObjectivesTable objectiveLoans = alias(objectives, 'objectiveLoans');

    // the date, which acts as the end point and everything before this day is inclusive
    // for onlyShowBasedOnTimeRange, but we don't want to include this day
    List<Stream<double?>> mergedStreams = [];
    for (TransactionWallet wallet in allWallets.list) {
      final totalAmt =
          transactions.amount.sum(filter: transactions.paid.equals(true));
      final query = selectOnly(transactions)
        ..join([
          innerJoin(categories,
              categories.categoryPk.equalsExp(transactions.categoryFk)),
          leftOuterJoin(
            budgets,
            budgets.budgetPk.equalsExp(transactions.sharedReferenceBudgetPk),
          ),
          leftOuterJoin(
            objectives,
            objectives.objectivePk.equalsExp(transactions.objectiveFk),
          ),
          leftOuterJoin(
            objectiveLoans,
            objectiveLoans.objectivePk.equalsExp(transactions.objectiveLoanFk),
          ),
          leftOuterJoin(subCategories,
              subCategories.categoryPk.equalsExp(transactions.subCategoryFk)),
        ])
        ..addColumns([totalAmt])
        ..where(transactions.walletFk.equals(wallet.walletPk) &
            // If we use a budget time period,
            // Only calculate the net spending within that period!
            (end == null
                ? onlyShowBasedOnTimeRange(transactions, start, end, budget)
                : budget == null
                    // Does this need to be isSmallerThanValue?
                    ? transactions.dateCreated.isSmallerOrEqualValue(end)
                    : onlyShowBasedOnTimeRange(
                        transactions, start, end, budget)) &
            // Should match that of getTransactionCategoryWithDay
            onlyShowTransactionBasedOnSearchQuery(
              transactions,
              search,
              withCategories: true,
              joinedWithSubcategoriesTable: subCategories,
              withBudgets: true,
              withObjectives: true,
              joinedWithObjectiveLoans: objectiveLoans,
            ) &
            // Pass in the subcategories table so we can search name based on subcategory
            onlyShowIfFollowsSearchFilters(
              transactions,
              searchFilters,
              joinedWithSubcategoriesTable: subCategories,
              joinedWithObjectiveLoans: objectiveLoans,
              joinedWithBudgets: true,
              joinedWithCategories: true,
              joinedWithObjectives: true,
            ) &
            onlyShowIfFollowsFilters(transactions,
                budget: budget,
                budgetTransactionFilters: budgetTransactionFilters,
                memberTransactionFilters: memberTransactionFilters) &
            onlyShowBasedOnExcludedCategoryFks(
                transactions, categoryFksExclude) &
            (onlyShowBasedOnCategoryFks(
                    transactions, categoryFks, categoryFksExclude) |
                onlyShowBasedOnSubcategoryFks(transactions, categoryFks)) &
            onlyShowBasedOnWalletFks(transactions, walletFks) &
            onlyShowIfMember(transactions, member) &
            onlyShowIfNotExcludedFromBudget(transactions, budget?.budgetPk) &
            onlyShowIfCertainBudget(
                transactions, onlyShowTransactionsBelongingToBudgetPk));
      mergedStreams.add(query
          .map((row) =>
              (row.read(totalAmt) ?? 0) *
              (amountRatioToPrimaryCurrency(allWallets, wallet.currency)))
          .watchSingle());
    }
    return totalDoubleStream(mergedStreams);
  }

  // Related query: watchTotalNetBeforeStartDateTransactionCategoryWithDay
  Stream<double?> watchTotalNetBeforeStartDate({
    required SearchFilters? searchFilters,
    required AllWallets allWallets,
    required DateTime startDate,
    required bool? isIncome,
  }) {
    // the date, which acts as the end point and everything before this day is inclusive
    // for onlyShowBasedOnTimeRange, but we don't want to include this day
    List<Stream<double?>> mergedStreams = [];
    for (TransactionWallet wallet in allWallets.list) {
      final totalAmt =
          transactions.amount.sum(filter: transactions.paid.equals(true));
      final query = selectOnly(transactions)
        ..addColumns([totalAmt])
        ..where(
          transactions.walletFk.equals(wallet.walletPk) &
              // This needs to be isSmallerThanValue
              // otherwise midnight transactions on start of month
              // will be counted twice in all spending page cumulative total!
              transactions.dateCreated.isSmallerThanValue(startDate) &
              onlyShowIfFollowsSearchFilters(
                transactions,
                searchFilters,
                joinedWithSubcategoriesTable: null,
                joinedWithCategories: false,
                joinedWithBudgets: false,
                joinedWithObjectives: false,
                joinedWithObjectiveLoans: null,
              ) &
              onlyShowBasedOnIncome(transactions, isIncome),
        );
      mergedStreams.add(query
          .map((row) =>
              (row.read(totalAmt) ?? 0) *
              (amountRatioToPrimaryCurrency(allWallets, wallet.currency)))
          .watchSingle());
    }
    return totalDoubleStream(mergedStreams);
  }

  Stream<double?> getTotalBeforeStartDateInTimeRangeFromCategories(
    DateTime start,
    List<String> categoryFks,
    bool allCategories,
    bool isPaidOnly,
    bool? isIncome,
    List<BudgetTransactionFilters>? budgetTransactionFilters,
    List<String>? memberTransactionFilters, {
    String? member,
    String? onlyShowTransactionsBelongingToBudgetPk,
    Budget? budget,
    List<String>? walletPks,
    required AllWallets allWallets,
    bool followCustomPeriodCycle = false,
    String cycleSettingsExtension = "",
    SearchFilters? searchFilters,
    DateTimeRange? forcedDateTimeRange,
  }) {
    // the date, which acts as the end point and everything before this day is inclusive
    // for onlyShowBasedOnTimeRange, but we don't want to include this day
    DateTime startDate = start.justDay(dayOffset: -1);
    List<Stream<double?>> mergedStreams = [];
    for (TransactionWallet wallet in allWallets.list) {
      final totalAmt = transactions.amount.sum(
          filter:
              evaluateIfNull(transactions.paid.equals(true), isPaidOnly, true));
      final query = selectOnly(transactions)
        ..addColumns([totalAmt])
        ..where(onlyShowIfFollowsSearchFilters(
              transactions,
              searchFilters,
              joinedWithSubcategoriesTable: null,
              joinedWithCategories: false,
              joinedWithBudgets: false,
              joinedWithObjectives: false,
              joinedWithObjectiveLoans: null,
            ) &
            transactions.walletFk.equals(wallet.walletPk) &
            onlyShowIfFollowCustomPeriodCycle(
              transactions,
              followCustomPeriodCycle,
              cycleSettingsExtension: cycleSettingsExtension,
              forcedDateTimeRange: forcedDateTimeRange,
            ) &
            evaluateIfNull(transactions.categoryFk.isIn(categoryFks),
                categoryFks.length <= 0 ? null : true, true) &
            onlyShowIfFollowsFilters(transactions,
                budget: budget,
                budgetTransactionFilters: budgetTransactionFilters,
                memberTransactionFilters: memberTransactionFilters) &
            onlyShowBasedOnTimeRange(transactions, null, startDate, budget) &
            onlyShowIfMember(transactions, member) &
            onlyShowIfNotExcludedFromBudget(transactions, budget?.budgetPk) &
            onlyShowIfCertainBudget(
                transactions, onlyShowTransactionsBelongingToBudgetPk) &
            onlyShowBasedOnWalletFks(transactions, walletPks) &
            onlyShowBasedOnIncome(transactions, isIncome));
      mergedStreams.add(query
          .map((row) =>
              (row.read(totalAmt) ?? 0) *
              (amountRatioToPrimaryCurrency(allWallets, wallet.currency)))
          .watchSingle());
    }
    return totalDoubleStream(mergedStreams);
  }

  // The total and number of everything getTransactionCategoryWithDay finds with
  // these filters, also what is left out of the list by its limit
  Stream<TotalWithCount> watchTotalWithCountOfSearch(
      AllWallets allWallets, SearchFilters? searchFilters) {
    final $CategoriesTable subCategories = alias(categories, 'subCategories');
    final $ObjectivesTable objectiveLoans = alias(objectives, 'objectiveLoans');
    final totalAmt =
        transactions.amount.sum(filter: transactions.paid.equals(true));
    final totalCount = transactions.transactionPk.count();
    final query = selectOnly(transactions)
      ..join([
        innerJoin(categories,
            categories.categoryPk.equalsExp(transactions.categoryFk)),
        leftOuterJoin(
          budgets,
          budgets.budgetPk.equalsExp(transactions.sharedReferenceBudgetPk),
        ),
        leftOuterJoin(
          objectives,
          objectives.objectivePk.equalsExp(transactions.objectiveFk),
        ),
        leftOuterJoin(
          objectiveLoans,
          objectiveLoans.objectivePk.equalsExp(transactions.objectiveLoanFk),
        ),
        leftOuterJoin(subCategories,
            subCategories.categoryPk.equalsExp(transactions.subCategoryFk)),
      ])
      ..addColumns([transactions.walletFk, totalAmt, totalCount])
      ..where(onlyShowIfFollowsSearchFilters(
        transactions,
        searchFilters,
        joinedWithSubcategoriesTable: subCategories,
        joinedWithBudgets: true,
        joinedWithCategories: true,
        joinedWithObjectives: true,
        joinedWithObjectiveLoans: objectiveLoans,
      ))
      ..groupBy([transactions.walletFk]);
    return query.watch().map((rows) {
      double total = 0;
      int count = 0;
      for (final row in rows) {
        total += (row.read(totalAmt) ?? 0) *
            amountRatioToPrimaryCurrencyGivenPk(
                allWallets, row.read(transactions.walletFk)!);
        count += row.read(totalCount) ?? 0;
      }
      return TotalWithCount(total: total, count: count);
    });
  }

  Stream<TotalWithCount?> watchTotalCountOfTransactionsWithSearchFilters({
    required AllWallets allWallets,
    SearchFilters? searchFilters,
    DateTimeRange? forcedDateTimeRange,
    bool followCustomPeriodCycle = false,
    String? cycleSettingsExtension = "",
  }) {
    List<Stream<TotalWithCount?>> mergedStreams = [];
    for (TransactionWallet wallet in allWallets.list) {
      final totalAmt = transactions.amount.sum();
      final totalCount = transactions.transactionPk.count();
      final $CategoriesTable subCategories = alias(categories, 'subCategories');
      final query = selectOnly(transactions)
        ..addColumns([totalAmt, totalCount])
        ..join([
          innerJoin(categories,
              categories.categoryPk.equalsExp(transactions.categoryFk)),
          leftOuterJoin(subCategories,
              subCategories.categoryPk.equalsExp(transactions.subCategoryFk)),
          leftOuterJoin(objectives,
              objectives.objectivePk.equalsExp(transactions.objectiveLoanFk)),
        ])
        ..where(onlyShowIfFollowsSearchFilters(
              transactions,
              searchFilters,
              joinedWithSubcategoriesTable: null,
              joinedWithCategories: false,
              joinedWithBudgets: false,
              joinedWithObjectives: false,
              joinedWithObjectiveLoans: null,
            ) &
            (cycleSettingsExtension == null
                ? Constant(true)
                : onlyShowIfFollowCustomPeriodCycle(
                    transactions,
                    followCustomPeriodCycle,
                    cycleSettingsExtension: cycleSettingsExtension,
                    forcedDateTimeRange: forcedDateTimeRange,
                  )) &
            transactions.paid.equals(true) &
            transactions.walletFk.equals(wallet.walletPk));
      mergedStreams.add(query.map((row) {
        // print(row.rawData.data);
        return TotalWithCount(
            total: (row.read(totalAmt) ?? 0) *
                (amountRatioToPrimaryCurrency(allWallets, wallet.currency)),
            count: row.read(totalCount) ?? 0);
      }).watchSingle());
    }
    return totalTotalWithCountStream(mergedStreams);
  }

  Stream<double?> watchTotalSpentGivenList(
      AllWallets allWallets, List<String> transactionPks) {
    List<Stream<double?>> mergedStreams = [];
    for (TransactionWallet wallet in allWallets.list) {
      final totalAmt = transactions.amount.sum();
      JoinedSelectStatement<$TransactionsTable, Transaction> query;

      query = (selectOnly(transactions)
        ..addColumns([totalAmt])
        ..where(
          transactions.transactionPk.isIn(transactionPks) &
              transactions.walletFk.equals(wallet.walletPk),
        ));
      mergedStreams.add(query
          .map(((row) =>
              (row.read(totalAmt) ?? 0) *
              (amountRatioToPrimaryCurrency(allWallets, wallet.currency))))
          .watchSingle());
    }

    return totalDoubleStream(mergedStreams);
  }

  // get total amount spent in each day
  Stream<double?> watchTotalSpentInTimeRangeFromCategories(
      {required AllWallets allWallets,
      required DateTime start,
      required DateTime end,
      required List<String>? categoryFks,
      required List<String>? categoryFksExclude,
      required List<BudgetTransactionFilters>? budgetTransactionFilters,
      required List<String>? memberTransactionFilters,
      bool allCashFlow = false,
      String? onlyShowTransactionsBelongingToBudgetPk,
      Budget? budget}) {
    DateTime startDate = start.justDay();
    DateTime endDate = end.justDay();
    List<Stream<double?>> mergedStreams = [];
    for (TransactionWallet wallet in allWallets.list) {
      final totalAmt =
          transactions.amount.sum(filter: transactions.paid.equals(true));

      JoinedSelectStatement<$TransactionsTable, Transaction> query =
          (selectOnly(transactions)
            ..addColumns([totalAmt])
            ..where(
              isInCategory(transactions, categoryFks, categoryFksExclude) &
                  onlyShowBasedOnTimeRange(
                      transactions, startDate, endDate, budget) &
                  // (allCashFlow
                  //     ? transactions.income.isIn([true, false])
                  //     : transactions.income.equals(false)) &
                  onlyShowBasedOnWalletFks(transactions, budget?.walletFks) &
                  onlyShowIfNotExcludedFromBudget(
                      transactions, budget?.budgetPk) &
                  onlyShowIfCertainBudget(
                      transactions, onlyShowTransactionsBelongingToBudgetPk) &
                  transactions.walletFk.equals(wallet.walletPk) &
                  onlyShowIfFollowsFilters(transactions,
                      budget: budget,
                      budgetTransactionFilters: budgetTransactionFilters,
                      memberTransactionFilters: memberTransactionFilters),
            ));

      mergedStreams.add(query
          .map(((row) =>
              (row.read(totalAmt) ?? 0) *
              (amountRatioToPrimaryCurrency(allWallets, wallet.currency))))
          .watchSingle());
    }
    return totalDoubleStream(mergedStreams);
  }

  Stream<double?> watchTotalSpentByCurrentUserOnly(
    AllWallets allWallets,
    DateTime start,
    DateTime end,
    String budgetPk,
  ) {
    DateTime startDate = start.justDay();
    DateTime endDate = end.justDay();

    List<Stream<double?>> mergedStreams = [];
    for (TransactionWallet wallet in allWallets.list) {
      final totalAmt =
          transactions.amount.sum(filter: transactions.paid.equals(true));
      JoinedSelectStatement<$TransactionsTable, Transaction> query =
          (selectOnly(transactions)
            ..addColumns([totalAmt])
            ..where(
                //transactions.income.equals(false) &
                transactions.walletFk.equals(wallet.walletPk) &
                    onlyShowBasedOnTimeRange(
                        transactions, startDate, endDate, null) &
                    onlyShowIfFollowsFilters(
                      transactions,
                      budget: null,
                      budgetTransactionFilters: null,
                      memberTransactionFilters: [
                        appStateSettings["currentUserEmail"] ?? ""
                      ],
                    ) &
                    transactions.sharedReferenceBudgetPk.equals(budgetPk)));
      mergedStreams.add(query
          .map(((row) =>
              (row.read(totalAmt) ?? 0) *
              (amountRatioToPrimaryCurrency(allWallets, wallet.currency))))
          .watchSingleOrNull());
    }

    return totalDoubleStream(mergedStreams);
  }

  Stream<double?> watchTotalSpentByUser(
      AllWallets allWallets,
      DateTime start,
      DateTime end,
      List<String>? categoryFks,
      List<String>? categoryFksExclude,
      String userEmail,
      String onlyShowTransactionsBelongingToBudgetPk,
      {bool allTime = false}) {
    DateTime startDate = start.justDay();
    DateTime endDate = end.justDay();
    List<Stream<double?>> mergedStreams = [];
    for (TransactionWallet wallet in allWallets.list) {
      final totalAmt =
          transactions.amount.sum(filter: transactions.paid.equals(true));
      JoinedSelectStatement<$TransactionsTable, Transaction> query;

      query = (selectOnly(transactions)
        ..addColumns([totalAmt])
        ..where((allTime
                ? transactions.dateCreated.isNotNull()
                : transactions.dateCreated
                    .isBetweenValues(startDate, endDate)) &
            //transactions.income.equals(false) &
            transactions.walletFk.equals(wallet.walletPk) &
            isInCategory(transactions, categoryFks, categoryFksExclude) &
            transactions.transactionOwnerEmail.equals(userEmail) &
            transactions.sharedReferenceBudgetPk
                .equals(onlyShowTransactionsBelongingToBudgetPk)));
      mergedStreams.add(query
          .map(((row) =>
              (row.read(totalAmt) ?? 0) *
              (amountRatioToPrimaryCurrency(allWallets, wallet.currency))))
          .watchSingleOrNull());
    }
    return totalDoubleStream(mergedStreams);
  }

  // The total amount of that category will always be that last column
  // print(snapshot.data![0].rawData.data["transactions.category_fk"]);
  // print(snapshot.data![0].rawData.data["c" + (snapshot.data![0].rawData.data.length).toString()]);
  Stream<List<CategoryWithTotal>>
      watchTotalSpentInEachCategoryInTimeRangeFromCategories({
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
    bool includeAllSubCategories = false,
    // if a transaction does not have a subcategory assigned, does it show up in the total?
    bool countUnassignedTransactions = false,
    String cycleSettingsExtension = "",
    SearchFilters? searchFilters,
    DateTimeRange? forcedDateTimeRange,
    bool paidOnly = true,
  }) {
    DateTime startDate = start.justDay();
    DateTime endDate = end.justDay();
    List<Stream<List<CategoryWithTotal>>> mergedStreams = [];

    for (TransactionWallet wallet in allWallets.list) {
      if (walletPks != null && walletPks.contains(wallet.walletPk) == false)
        continue;
      final totalAmt = transactions.amount.sum(
          filter: (paidOnly == true
              ? transactions.paid.equals(true)
              : Constant(true)));
      final totalCount = transactions.transactionPk.count();

      final query = (select(transactions)
        ..where((tbl) {
          // This query should match that of the one above!
          // watchTotalOfBudget
          // If you make changes to this, make changes here: watchTotalOfBudget
          return onlyShowIfFollowsSearchFilters(
                tbl,
                searchFilters,
                joinedWithSubcategoriesTable: null,
                joinedWithCategories: false,
                joinedWithBudgets: false,
                joinedWithObjectives: false,
                joinedWithObjectiveLoans: null,
              ) &
              onlyShowBasedOnTimeRange(transactions, startDate, endDate, budget,
                  allTime: allTime) &
              isInCategory(tbl, categoryFks, categoryFksExclude) &
              onlyShowBasedOnWalletFks(tbl, budget?.walletFks) &
              onlyShowIfNotBalanceCorrection(transactions, isIncome) &
              onlyShowIfFollowCustomPeriodCycle(
                transactions,
                followCustomPeriodCycle,
                cycleSettingsExtension: cycleSettingsExtension,
                forcedDateTimeRange: forcedDateTimeRange,
              ) &
              // evaluateIfNull(tbl.income.equals(income ?? false), income, true) &
              transactions.walletFk.equals(wallet.walletPk) &
              onlyShowIfFollowsFilters(tbl,
                  budget: budget,
                  budgetTransactionFilters: budgetTransactionFilters,
                  memberTransactionFilters: memberTransactionFilters) &
              onlyShowIfMember(tbl, member) &
              onlyShowBasedOnIncome(tbl, isIncome) &
              onlyShowIfNotExcludedFromBudget(tbl, budget?.budgetPk) &
              onlyShowIfCertainBudget(
                  tbl, onlyShowTransactionsBelongingToBudgetPk) &
              (mainCategoryPkIfSubCategories == null
                  ? Constant(true)
                  : transactions.categoryFk
                      .equals(mainCategoryPkIfSubCategories));
        })
        ..orderBy([(c) => OrderingTerm.desc(c.dateCreated)]));
      mergedStreams.add((query.join([
        leftOuterJoin(
            categories,
            includeAllSubCategories == true
                ? ((categories.categoryPk
                            .equalsExp(transactions.subCategoryFk) &
                        transactions.subCategoryFk.isNotNull()) |
                    (countUnassignedTransactions == true
                        ? categories.categoryPk
                            .equalsExp(transactions.categoryFk)
                        : (categories.categoryPk
                                .equalsExp(transactions.categoryFk) &
                            transactions.subCategoryFk.isNull())))
                : mainCategoryPkIfSubCategories == null
                    ? categories.categoryPk.equalsExp(transactions.categoryFk)
                    : (categories.categoryPk
                            .equalsExp(transactions.subCategoryFk) |
                        categories.categoryPk
                            .equalsExp(transactions.categoryFk))),
        leftOuterJoin(
            categoryBudgetLimits,
            categoryBudgetLimits.categoryFk.equalsExp(categories.categoryPk) &
                evaluateIfNull(
                    categoryBudgetLimits.budgetFk
                        .equals(budget?.budgetPk ?? "0"),
                    budget,
                    false))
      ])
            ..addColumns([totalAmt, totalCount])
            ..groupBy([categories.categoryPk]))
          // totalCategoryTotalStream takes care of the ordering!
          .map((row) {
        final TransactionCategory category = row.readTable(categories);
        CategoryBudgetLimit? categoryBudgetLimit =
            row.readTableOrNull(categoryBudgetLimits);

        final double? total = (row.read(totalAmt) ?? 0) *
            (amountRatioToPrimaryCurrency(allWallets, wallet.currency));
        final int? transactionCount = row.read(totalCount);
        return CategoryWithTotal(
            category: category,
            categoryBudgetLimit: categoryBudgetLimit,
            total: total ?? 0,
            transactionCount: transactionCount ?? -1);
      }).watch());
    }

    return totalCategoryTotalStream(mergedStreams);

    // Stream<List<TransactionCategory>> allCategoriesWatched =
    //     watchAllCategories();

    // return StreamZip(mergedStreams).map((values) {
    //   List<CategoryWithTotal> allCategoriesWithTotals = [];
    //   for (List<CategoryWithTotal> categoriesWithTotal in values) {
    //     allCategoriesWithTotals.addAll(categoriesWithTotal);
    //   }
    //   // Add categories with total amount of 0
    //   allCategoriesWatched
    //       .expand((categories) => categories)
    //       .forEach((TransactionCategory category) {
    //     if (!allCategoriesWithTotals
    //         .any((c) => c.category.categoryPk == category.categoryPk)) {
    //       allCategoriesWithTotals.add(CategoryWithTotal(
    //           category: category, total: 0, transactionCount: 0));
    //     }
    //   });
    //   return allCategoriesWithTotals;
    // });
  }

  // Remove balance correction and
  // remove loans transactions here - we don't want loans to contribute to our other totals, only net
  Expression<bool> onlyShowIfOnlyExpenseAndIncome(
      $TransactionsTable tbl, bool enabled) {
    return (enabled == false ? Constant(true) : Constant(false)) |
        ((tbl.objectiveLoanFk.isNull() &
            tbl.type.isNotInValues(
                [TransactionSpecialType.credit, TransactionSpecialType.debt]) &
            tbl.categoryFk.equals("0").not()));
  }

  Stream<TotalWithCount?> watchTotalWithCountOfUpcomingOverdue({
    required AllWallets allWallets,
    required bool? isOverdueTransactions,
    String? searchString,
    bool followCustomPeriodCycle = false,
    String cycleSettingsExtension = "",
    SearchFilters? searchFilters,
    DateTimeRange? forcedDateTimeRange,
  }) {
    List<Stream<TotalWithCount?>> mergedStreams = [];
    for (TransactionWallet wallet in allWallets.list) {
      final totalAmt = transactions.amount.sum();
      final totalCount = transactions.transactionPk.count();
      final $CategoriesTable subCategories = alias(categories, 'subCategories');
      final query = selectOnly(transactions)
        ..addColumns([totalAmt, totalCount])
        ..join([
          innerJoin(categories,
              categories.categoryPk.equalsExp(transactions.categoryFk)),
          leftOuterJoin(subCategories,
              subCategories.categoryPk.equalsExp(transactions.subCategoryFk)),
        ])
        ..where(onlyShowIfFollowsSearchFilters(
              transactions,
              searchFilters,
              joinedWithSubcategoriesTable: null,
              joinedWithCategories: false,
              joinedWithBudgets: false,
              joinedWithObjectives: false,
              joinedWithObjectiveLoans: null,
            ) &
            onlyShowIfFollowCustomPeriodCycle(
              transactions,
              followCustomPeriodCycle,
              cycleSettingsExtension: cycleSettingsExtension,
              forcedDateTimeRange: forcedDateTimeRange,
            ) &
            onlyShowTransactionBasedOnSearchQuery(
              transactions,
              searchString,
              withCategories: true,
              joinedWithSubcategoriesTable: subCategories,
              joinedWithObjectiveLoans: null,
            ) &
            // transactions.income.equals(false) &
            transactions.paid.equals(false) &
            transactions.skipPaid.equals(false) &
            transactions.walletFk.equals(wallet.walletPk) &
            (isOverdueTransactions == null
                ? Constant(true)
                : isOverdueTransactions == true
                    ? transactions.dateCreated
                        .isSmallerThanValue(DateTime.now())
                    : transactions.dateCreated
                        .isBiggerThanValue(DateTime.now())) &
            (transactions.type
                    .equals(TransactionSpecialType.subscription.index) |
                transactions.type
                    .equals(TransactionSpecialType.repetitive.index) |
                transactions.type
                    .equals(TransactionSpecialType.upcoming.index)));
      mergedStreams.add(query
          .map((row) => TotalWithCount(
              total: (row.read(totalAmt) ?? 0) *
                  (amountRatioToPrimaryCurrency(allWallets, wallet.currency)),
              count: row.read(totalCount) ?? 0))
          .watchSingle());
    }
    return totalTotalWithCountStream(mergedStreams);
  }

  // Related query: watchTotalWithCountOfCreditDebtLongTermLoansOffset
  Stream<TotalWithCount?> watchTotalWithCountOfCreditDebt({
    required AllWallets allWallets,
    required bool? isCredit,
    String? searchString,
    bool followCustomPeriodCycle = false,
    String? cycleSettingsExtension = "",
    SearchFilters? searchFilters,
    DateTimeRange? forcedDateTimeRange,
    // selectedTab == 0 : one-time
    // selectedTab == 1 : long-term
    // Only apply selectedTab when searching
    required int? selectedTab,
  }) {
    List<Stream<TotalWithCount?>> mergedStreams = [];
    for (TransactionWallet wallet in allWallets.list) {
      final totalAmt = transactions.amount.sum();
      final totalCount = transactions.transactionPk.count();
      final $CategoriesTable subCategories = alias(categories, 'subCategories');
      final query = selectOnly(transactions)
        ..addColumns([totalAmt, totalCount])
        ..join([
          innerJoin(categories,
              categories.categoryPk.equalsExp(transactions.categoryFk)),
          leftOuterJoin(subCategories,
              subCategories.categoryPk.equalsExp(transactions.subCategoryFk)),
          leftOuterJoin(objectives,
              objectives.objectivePk.equalsExp(transactions.objectiveLoanFk)),
        ])
        ..where(
          onlyShowIfFollowsSearchFilters(
                transactions,
                searchFilters,
                joinedWithSubcategoriesTable: null,
                joinedWithCategories: false,
                joinedWithBudgets: false,
                joinedWithObjectives: false,
                joinedWithObjectiveLoans: null,
              ) &
              (cycleSettingsExtension == null
                  ? Constant(true)
                  : onlyShowIfFollowCustomPeriodCycle(
                      transactions,
                      followCustomPeriodCycle,
                      cycleSettingsExtension: cycleSettingsExtension,
                      forcedDateTimeRange: forcedDateTimeRange,
                    )) &
              (transactions.objectiveLoanFk.isNull() |
                  objectives.archived.equals(false)) &
              (selectedTab == 0 && searchString != null
                  ? transactions.objectiveLoanFk.isNull()
                  : selectedTab == 1 && searchString != null
                      ? transactions.objectiveLoanFk.isNotNull()
                      : Constant(true)) &
              (selectedTab == 0 ||
                      selectedTab == null ||
                      searchString == null ||
                      searchString == ""
                  ? (onlyShowTransactionBasedOnSearchQuery(
                      transactions,
                      searchString,
                      withCategories: true,
                      joinedWithSubcategoriesTable: subCategories,
                      joinedWithObjectiveLoans: null,
                    ))
                  // Only apply this tab specific total when searching
                  : ((objectives.name
                      .collate(Collate.noCase)
                      .like("%" + (searchString ?? "") + "%")))) &
              transactions.paid.equals(true) &
              transactions.walletFk.equals(wallet.walletPk) &
              (isCredit == null
                  ? transactions.type
                          .equals(TransactionSpecialType.credit.index) |
                      transactions.type
                          .equals(TransactionSpecialType.debt.index) |
                      transactions.objectiveLoanFk.isNotNull()
                  : isCredit
                      ? transactions.type
                              .equals(TransactionSpecialType.credit.index) |
                          (transactions.objectiveLoanFk.isNotNull() &
                              objectives.income.equals(true))
                      : transactions.type
                              .equals(TransactionSpecialType.debt.index) |
                          (transactions.objectiveLoanFk.isNotNull() &
                              objectives.income.equals(false))),
        );
      mergedStreams.add(query.map((row) {
        // print(row.rawData.data);
        return TotalWithCount(
            total: (row.read(totalAmt) ?? 0) *
                (amountRatioToPrimaryCurrency(allWallets, wallet.currency)),
            count: row.read(totalCount) ?? 0);
      }).watchSingle());
    }
    return totalTotalWithCountStream(mergedStreams);
  }

  // Related query: watchTotalWithCountOfCreditDebt
  Stream<TotalWithCount?> watchTotalWithCountOfCreditDebtLongTermLoansOffset({
    required AllWallets allWallets,
    required bool? isCredit,
    String? searchString,
    bool followCustomPeriodCycle = false,
    String? cycleSettingsExtension = "",
    SearchFilters? searchFilters,
    DateTimeRange? forcedDateTimeRange,
    // selectedTab == 0 : one-time
    // selectedTab == 1 : long-term
    // Only apply selectedTab when searching
    required int? selectedTab,
  }) {
    List<Stream<TotalWithCount?>> mergedStreams = [];
    for (TransactionWallet wallet in allWallets.list) {
      // Add the total offsets of objective amounts
      Expression<double> totalAmtObjective = objectives.amount.sum();
      Expression<bool> objectiveIncome = objectives.income;
      final queryTotalObjectiveAmountOffset = selectOnly(objectives)
        ..addColumns([totalAmtObjective, objectiveIncome])
        ..where(objectives.archived.equals(false) &
            objectives.type.equals(ObjectiveType.loan.index) &
            objectives.walletFk.equals(wallet.walletPk) &
            getIsDifferenceOnlyLoanFromTable(objectives).equals(false) &
            (selectedTab == 0 && searchString != null
                ? Constant(false)
                : Constant(true)) &
            (selectedTab == 0 ||
                    selectedTab == null ||
                    searchString == null ||
                    searchString == ""
                ? Constant(true)
                // Only apply this tab specific total when searching
                : (objectives.name
                    .collate(Collate.noCase)
                    .like("%" + (searchString ?? "") + "%"))) &
            (isCredit == null
                ? Constant(true)
                : isCredit
                    ? objectives.income.equals(true)
                    : objectives.income.equals(false)));
      mergedStreams.add(queryTotalObjectiveAmountOffset.map((row) {
        // print(row.rawData.data);
        return TotalWithCount(
            total: (row.read(totalAmtObjective) ?? 0).abs() *
                ((row.read(objectiveIncome) ?? true) ? -1 : 1) *
                (amountRatioToPrimaryCurrency(allWallets, wallet.currency)),
            count: 0);
      }).watchSingle());
    }
    return totalTotalWithCountStream(mergedStreams);
  }
}
