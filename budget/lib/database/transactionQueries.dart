part of 'tables.dart';

// Finds, saves and deletes transactions.
extension TransactionQueries on FinanceDatabase {
  //get transactions that occurred on a given date
  (Stream<List<Transaction>>, Future<List<Transaction>>) getTransactionWithDate(
      DateTime date) {
    final SimpleSelectStatement<$TransactionsTable, Transaction> query =
        select(transactions)..where((tbl) => tbl.dateCreated.equals(date));
    return (query.watch(), query.get());
  }

  //get transactions that occurred on a given day and category
  Stream<List<TransactionWithCategory>> getTransactionCategoryWithDay(
    DateTime? start,
    DateTime? end, {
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
    JoinedSelectStatement<HasResultSet, dynamic> query;

    query = select(transactions).join([
      innerJoin(
          categories, categories.categoryPk.equalsExp(transactions.categoryFk)),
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
      ..limit(limit ?? DEFAULT_LIMIT, offset: null)
      ..orderBy([
        // This will bring unpaid transactions to the top of the list
        // Before it brought it to the top of the day, but now
        // This returns all transactions within a time range
        // (t) => OrderingTerm(
        //       expression: (t.type
        //                   .equalsValue(TransactionSpecialType.repetitive) |
        //               t.type.equalsValue(
        //                   TransactionSpecialType.subscription) |
        //               t.type.equalsValue(TransactionSpecialType.upcoming)) &
        //           t.paid.equals(false),
        //       mode: OrderingMode.desc,
        //     ),
        OrderingTerm.desc(transactions.dateCreated),
        OrderingTerm.desc(transactions.dateTimeModified),
      ])
      ..where(
        // Should match that of getTransactionCategoryWithDay
        onlyShowTransactionBasedOnSearchQuery(transactions, search,
                withCategories: true,
                joinedWithSubcategoriesTable: subCategories,
                withBudgets: true,
                withObjectives: true,
                joinedWithObjectiveLoans: objectiveLoans) &
            // Pass in the subcategories table so we can search name based on subcategory
            onlyShowIfFollowsSearchFilters(
              transactions,
              searchFilters,
              joinedWithSubcategoriesTable: subCategories,
              joinedWithBudgets: true,
              joinedWithCategories: true,
              joinedWithObjectives: true,
              joinedWithObjectiveLoans: objectiveLoans,
            ) &
            onlyShowIfFollowsFilters(transactions,
                budget: budget,
                budgetTransactionFilters: budgetTransactionFilters,
                memberTransactionFilters: memberTransactionFilters) &
            onlyShowBasedOnTimeRange(transactions, start, end, budget) &
            onlyShowBasedOnExcludedCategoryFks(
                transactions, categoryFksExclude) &
            (onlyShowBasedOnCategoryFks(
                    transactions, categoryFks, categoryFksExclude) |
                onlyShowBasedOnSubcategoryFks(transactions, categoryFks)) &
            onlyShowBasedOnWalletFks(transactions, walletFks) &
            onlyShowIfMember(transactions, member) &
            //onlyShowIfNotExcludedFromBudget(transactions, budget?.budgetPk) &
            onlyShowIfCertainBudget(
                transactions, onlyShowTransactionsBelongingToBudgetPk),
      );

    return query.watch().map((rows) => rows.map((row) {
          Transaction transaction = row.readTable(transactions);
          if (budget?.budgetPk != null &&
              transaction.budgetFksExclude != null &&
              transaction.budgetFksExclude?.contains(budget?.budgetPk) ==
                  true) {
            transaction = transaction.copyWith(paid: false);
          }
          return TransactionWithCategory(
            category: row.readTable(categories),
            transaction: transaction,
            budget: row.readTableOrNull(budgets),
            objective: row.readTableOrNull(objectives),
            subCategory: row.readTableOrNull(subCategories),
            objectiveLoan: row.readTableOrNull(objectiveLoans),
          );
        }).toList());
  }

  Stream<RangeValues> getHighestLowestAmount(SearchFilters searchFilters) {
    final max = transactions.amount.max();
    final min = transactions.amount.min();
    final query = selectOnly(transactions)
      ..where(onlyShowIfFollowsSearchFilters(
        transactions,
        searchFilters,
        joinedWithBudgets: false,
        joinedWithCategories: false,
        joinedWithObjectives: false,
        joinedWithSubcategoriesTable: null,
        joinedWithObjectiveLoans: null,
      ))
      ..addColumns([max, min]);
    return query
        .map((row) => RangeValues(row.read(min) ?? 0, row.read(max) ?? 0))
        .watchSingle();
  }

  // Unused
  Stream<List<DateTime?>> getUniqueDates({
    required DateTime? start,
    required DateTime? end,
    String search = "",
    // Search will be ignored... if these params are passed in
    List<String>? categoryFks,
    List<String>? categoryFksExclude,
    List<String> walletFks = const [],
    bool? income,
    required List<BudgetTransactionFilters>? budgetTransactionFilters,
    required List<String>? memberTransactionFilters,
    String? member,
    String? onlyShowTransactionsBelongingToBudgetPk,
    Budget? budget,
    int? limit,
    SearchFilters? searchFilters,
  }) {
    DateTime? startDate = start == null ? null : start.justDay();
    DateTime? endDate = end == null ? null : end.justDay();
    final $CategoriesTable subCategories = alias(categories, 'subCategories');

    final query = selectOnly(transactions, distinct: true)
      ..join([
        leftOuterJoin(categories,
            categories.categoryPk.equalsExp(transactions.categoryFk)),
        leftOuterJoin(subCategories,
            subCategories.categoryPk.equalsExp(transactions.subCategoryFk)),
      ])
      ..orderBy([OrderingTerm.desc(transactions.dateCreated)])
      ..where(
        onlyShowTransactionBasedOnSearchQuery(transactions, search,
                withCategories: true,
                joinedWithSubcategoriesTable: subCategories,
                joinedWithObjectiveLoans: null) &
            onlyShowIfFollowsSearchFilters(
              transactions,
              searchFilters,
              joinedWithCategories: true,
              joinedWithSubcategoriesTable: subCategories,
              joinedWithBudgets: false,
              joinedWithObjectives: false,
              joinedWithObjectiveLoans: null,
            ) &
            onlyShowIfFollowsFilters(transactions,
                budget: budget,
                budgetTransactionFilters: budgetTransactionFilters,
                memberTransactionFilters: memberTransactionFilters) &
            onlyShowBasedOnTimeRange(transactions, startDate, endDate, budget) &
            onlyShowBasedOnExcludedCategoryFks(
                transactions, categoryFksExclude) &
            (onlyShowBasedOnCategoryFks(
                    transactions, categoryFks, categoryFksExclude) |
                onlyShowBasedOnSubcategoryFks(transactions, categoryFks)) &
            onlyShowBasedOnWalletFks(transactions, walletFks) &
            onlyShowBasedOnIncome(transactions, income) &
            onlyShowIfMember(transactions, member) &
            onlyShowIfNotExcludedFromBudget(transactions, budget?.budgetPk) &
            onlyShowIfCertainBudget(
                transactions, onlyShowTransactionsBelongingToBudgetPk),
      )
      ..addColumns([transactions.dateCreated])
      ..where(transactions.dateCreated.isNotNull())
      ..limit(limit ?? DEFAULT_LIMIT, offset: null);

    if (limit == null)
      return query.map((row) => row.read(transactions.dateCreated)).watch();
    else
      return query
          .map((row) => row.read(transactions.dateCreated))
          .watch()
          .map((list) => list.reversed.toList());
  }

  //watch all transactions sorted by date
  Stream<List<Transaction>> watchAllTransactions(
      {int? limit, DateTime? startDate, DateTime? endDate}) {
    return (select(transactions)
          ..where((tbl) {
            if (startDate != null && endDate != null) {
              return tbl.dateCreated.isBiggerOrEqualValue(startDate) &
                  tbl.dateCreated.isSmallerOrEqualValue(endDate);
            } else {
              return tbl.walletFk.isNotNull();
            }
          })
          ..orderBy([(b) => OrderingTerm.desc(b.dateCreated)])
          ..limit(limit ?? DEFAULT_LIMIT))
        .watch();
  }

  // This gets all overdue subscription transactions
  (Stream<List<Transaction>>, Future<List<Transaction>>) getAllSubscriptions() {
    final query = select(transactions)
      ..orderBy([(t) => OrderingTerm.asc(t.dateCreated)])
      ..where(
        (transaction) =>
            transactions.paid.equals(false) &
            transactions.type
                .equals(TransactionSpecialType.subscription.index) &
            transactions.skipPaid.equals(false),
      );
    return (query.watch(), query.get());
  }

  // This gets all overdue upcoming transactions
  (Stream<List<Transaction>>, Future<List<Transaction>>)
      getAllOverdueUpcomingTransactions() {
    final query = select(transactions)
      ..orderBy([(t) => OrderingTerm.asc(t.dateCreated)])
      ..where(
        (transaction) =>
            transactions.paid.equals(false) &
            transactions.type.equals(TransactionSpecialType.upcoming.index) &
            transactions.skipPaid.equals(false),
      );
    return (query.watch(), query.get());
  }

  // This gets all overdue repetitive transactions
  (Stream<List<Transaction>>, Future<List<Transaction>>)
      getAllOverdueRepetitiveTransactions() {
    final query = select(transactions)
      ..orderBy([(t) => OrderingTerm.asc(t.dateCreated)])
      ..where(
        (transaction) =>
            transactions.paid.equals(false) &
            transactions.type.equals(TransactionSpecialType.repetitive.index) &
            transactions.skipPaid.equals(false),
      );
    return (query.watch(), query.get());
  }

  // This only gets upcoming transactions that are past the current time
  Future<List<Transaction>> getAllUpcomingTransactions(
      {int? limit, DateTime? startDate, DateTime? endDate}) {
    final query = select(transactions)
      ..orderBy([(b) => OrderingTerm.asc(b.dateCreated)])
      ..where((transaction) =>
          transactions.skipPaid.equals(false) &
          transactions.paid.equals(false) &
          transactions.dateCreated
              .isBiggerThanValue(startDate ?? DateTime.now()) &
          transactions.dateCreated.isSmallerThanValue(
              endDate ?? DateTime.now().add(Duration(days: 1000))) &
          (transactions.type.equals(TransactionSpecialType.subscription.index) |
              transactions.type
                  .equals(TransactionSpecialType.repetitive.index) |
              transactions.type.equals(TransactionSpecialType.upcoming.index)));
    return query.get();
  }

  Stream<List<Transaction>> watchAllUpcomingTransactions(String? searchString,
      {int? limit, DateTime? startDate, DateTime? endDate, bool? isIncome}) {
    final query = select(transactions)
      ..orderBy([(b) => OrderingTerm.asc(b.dateCreated)])
      ..where((transactions) =>
          onlyShowBasedOnIncome(transactions, isIncome) &
          transactions.skipPaid.equals(false) &
          transactions.paid.equals(false) &
          transactions.dateCreated
              .isBiggerThanValue(startDate ?? DateTime.now()) &
          transactions.dateCreated.isSmallerThanValue(
              endDate ?? DateTime.now().add(Duration(days: 1000))) &
          (transactions.type.equals(TransactionSpecialType.subscription.index) |
              transactions.type
                  .equals(TransactionSpecialType.repetitive.index) |
              transactions.type.equals(TransactionSpecialType.upcoming.index)));
    return query.watch();
  }

  Stream<List<Transaction>> watchAllOverdueUpcomingTransactions(
      bool? isOverdueTransactions,
      {int? limit,
      String? searchString}) {
    final $CategoriesTable subCategories = alias(categories, 'subCategories');
    final query = select(transactions).join([
      innerJoin(
          categories, categories.categoryPk.equalsExp(transactions.categoryFk)),
      leftOuterJoin(subCategories,
          subCategories.categoryPk.equalsExp(transactions.subCategoryFk)),
    ])
      ..orderBy([OrderingTerm.asc(transactions.dateCreated)])
      ..where(onlyShowTransactionBasedOnSearchQuery(
            transactions,
            searchString,
            withCategories: true,
            joinedWithSubcategoriesTable: subCategories,
            joinedWithObjectiveLoans: null,
          ) &
          transactions.skipPaid.equals(false) &
          transactions.paid.equals(false) &
          (isOverdueTransactions == null
              ? Constant(true)
              : isOverdueTransactions == true
                  ? transactions.dateCreated.isSmallerThanValue(DateTime.now())
                  : transactions.dateCreated
                      .isBiggerThanValue(DateTime.now())) &
          (transactions.type.equals(TransactionSpecialType.subscription.index) |
              transactions.type
                  .equals(TransactionSpecialType.repetitive.index) |
              transactions.type.equals(TransactionSpecialType.upcoming.index)));

    return query.map((row) => row.readTable(transactions)).watch();
  }

  //get dates of all transactions in the month and year
  Stream<List<DateTime>> getTransactionDays(DateTime date) {
    final query = (select(transactions)
      ..where((tbl) {
        final dateCreated = tbl.dateCreated;
        return dateCreated.year.equals(date.year) &
            dateCreated.month.equals(date.month);
      }));

    return query.map((tbl) => tbl.dateCreated.justDay()).watch();
  }

  Future<List<Transaction>> getAllPreviewTransactions() {
    return (select(transactions)
          ..where((tbl) =>
              tbl.methodAdded.equalsValue(MethodAdded.preview) &
              tbl.methodAdded.isNotNull()))
        .get();
  }

  // The card purchases that are not paid back yet, see CreditCards.borrowed
  Stream<BorrowedTransactions> watchBorrowedTransactions() {
    final query = selectOnly(transactions)
      ..addColumns([
        transactions.transactionPk,
        transactions.walletFk,
        transactions.amount,
        wallets.decimals,
      ])
      ..join([
        innerJoin(wallets, wallets.walletPk.equalsExp(transactions.walletFk),
            useColumns: false),
      ])
      ..where(wallets.isCredit.equals(true) & transactions.paid.equals(true))
      ..orderBy([
        OrderingTerm.desc(transactions.dateCreated),
        OrderingTerm.desc(transactions.transactionPk),
      ]);
    return query.watch().map((rows) => BorrowedTransactions(
          CreditCards.borrowed([
            for (final row in rows)
              CardEntry(
                transactionPk: row.read(transactions.transactionPk)!,
                walletPk: row.read(transactions.walletFk)!,
                amount: row.read(transactions.amount)!,
                decimals: row.read(wallets.decimals)!,
              )
          ]),
        ));
  }

  Future<List<TransactionWithCategory>>
      getAllTransactionsWithCategoryWalletBudgetObjectiveSubCategory(
          Expression<bool> Function($TransactionsTable) filter) async {
    final subCategories = alias(categories, 'subCategories');
    final $ObjectivesTable objectiveLoans = alias(objectives, 'objectiveLoans');
    final query = (select(transactions)
          ..where(filter)
          ..orderBy([(t) => OrderingTerm.desc(t.dateCreated)]))
        .join([
      innerJoin(
        categories,
        categories.categoryPk.equalsExp(transactions.categoryFk),
      ),
      innerJoin(
        wallets,
        wallets.walletPk.equalsExp(transactions.walletFk),
      ),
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
    ]);

    final rows = await query.get();

    return rows.map((row) {
      return TransactionWithCategory(
        category: row.readTable(categories),
        transaction: row.readTable(transactions),
        wallet: row.readTableOrNull(wallets),
        budget: row.readTableOrNull(budgets),
        objective: row.readTableOrNull(objectives),
        subCategory: row.readTableOrNull(subCategories),
        objectiveLoan: row.readTableOrNull(objectiveLoans),
      );
    }).toList();
  }

  Stream<List<MethodAdded?>> watchAllDistinctMethodAdded(
      {SearchFilters? searchFilters}) {
    final query = selectOnly(transactions, distinct: true)
      ..addColumns([transactions.methodAdded])
      ..where(onlyShowIfFollowsSearchFilters(
        transactions,
        searchFilters,
        joinedWithSubcategoriesTable: null,
        joinedWithCategories: false,
        joinedWithBudgets: false,
        joinedWithObjectives: false,
        joinedWithObjectiveLoans: null,
      ));
    return query
        .map((row) => row.read(transactions.methodAdded) == null
            ? null
            : MethodAdded.values[row.read(transactions.methodAdded) ?? 0])
        .watch();
  }

  Future<Transaction> getTransactionFromRowId(int rowId) {
    return (select(transactions)..where((t) => t.rowId.equals(rowId)))
        .getSingle();
  }

  Future<Transaction> getTransactionFromPk(String transactionPk) {
    return (select(transactions)
          ..where((t) => t.transactionPk.equals(transactionPk)))
        .getSingle();
  }

  Future<Transaction?> tryGetTransactionFromPk(String transactionPk) {
    return (select(transactions)
          ..where((t) => t.transactionPk.equals(transactionPk)))
        .getSingleOrNull();
  }

  Future<List<Transaction>> getTransactionsFromPk(List<String> transactionPks) {
    return (select(transactions)
          ..where((t) => t.transactionPk.isIn(transactionPks)))
        .get();
  }

  Future<List<Transaction>> getTransactionsFromPks(
      List<String> transactionPks) {
    return (select(transactions)
          ..where((t) => t.transactionPk.isIn(transactionPks)))
        .get();
  }

  Future<List<Transaction>> getTransactionsSortedFromPk(
      List<String> transactionPks) {
    return (select(transactions)
          ..where((t) => t.transactionPk.isIn(transactionPks))
          ..orderBy([(t) => OrderingTerm.desc(t.dateCreated)]))
        .get();
  }

  // Every transaction from the start of `start`'s minute to the end of `end`'s
  // minute, used to find rows of a CSV file that are already saved
  Future<List<Transaction>> getTransactionsBetween(
      DateTime start, DateTime end) {
    DateTime from =
        DateTime(start.year, start.month, start.day, start.hour, start.minute);
    DateTime to =
        DateTime(end.year, end.month, end.day, end.hour, end.minute + 1);
    return (select(transactions)
          ..where((tbl) =>
              tbl.dateCreated.isBiggerOrEqualValue(from) &
              tbl.dateCreated.isSmallerThanValue(to)))
        .get();
  }

  // get all transactions that occurred in a given time period that belong to categories
  Stream<List<Transaction>> getTransactionsInTimeRangeFromCategories(
    DateTime start,
    DateTime end,
    List<String>? categoryFks,
    List<String>? categoryFksExclude,
    bool isPaidOnly,
    bool? isIncome,
    List<BudgetTransactionFilters>? budgetTransactionFilters,
    List<String>? memberTransactionFilters, {
    String? member,
    String? onlyShowTransactionsBelongingToBudgetPk,
    Budget? budget,
    List<String>? walletPks,
    bool followCustomPeriodCycle = false,
    String cycleSettingsExtension = "",
    SearchFilters? searchFilters,
    DateTimeRange? forcedDateTimeRange,
  }) {
    DateTime startDate = start.justDay();
    DateTime endDate = end.justDay();
    return (select(transactions)
          ..where((tbl) {
            return onlyShowIfFollowsSearchFilters(
                  transactions,
                  searchFilters,
                  joinedWithSubcategoriesTable: null,
                  joinedWithCategories: false,
                  joinedWithBudgets: false,
                  joinedWithObjectives: false,
                  joinedWithObjectiveLoans: null,
                ) &
                isInCategory(tbl, categoryFks, categoryFksExclude) &
                evaluateIfNull(tbl.paid.equals(true), isPaidOnly, true) &
                onlyShowIfFollowCustomPeriodCycle(
                  transactions,
                  followCustomPeriodCycle,
                  cycleSettingsExtension: cycleSettingsExtension,
                  forcedDateTimeRange: forcedDateTimeRange,
                ) &
                onlyShowIfFollowsFilters(tbl,
                    budget: budget,
                    budgetTransactionFilters: budgetTransactionFilters,
                    memberTransactionFilters: memberTransactionFilters) &
                onlyShowBasedOnTimeRange(tbl, startDate, endDate, budget) &
                onlyShowIfMember(tbl, member) &
                onlyShowIfNotExcludedFromBudget(tbl, budget?.budgetPk) &
                onlyShowIfCertainBudget(
                    tbl, onlyShowTransactionsBelongingToBudgetPk) &
                onlyShowBasedOnWalletFks(tbl, walletPks) &
                onlyShowBasedOnWalletFks(tbl, budget?.walletFks) &
                onlyShowBasedOnIncome(tbl, isIncome);
          })
          ..orderBy([(t) => OrderingTerm.desc(t.dateCreated)]))
        .watch();
  }

  Stream<List<Transaction>> watchAllTransactionsByUser(
      {int? limit,
      required DateTime start,
      required DateTime end,
      required List<String>? categoryFks,
      required List<String>? categoryFksExclude,
      required String userEmail}) {
    DateTime startDate = start.justDay();
    DateTime endDate = end.justDay();
    return (select(transactions)
          ..where((tbl) {
            return tbl.dateCreated.isBetweenValues(startDate, endDate) &
                tbl.paid.equals(true) &
                isExpenseSide(tbl) &
                isInCategory(tbl, categoryFks, categoryFksExclude) &
                tbl.transactionOwnerEmail.equals(userEmail);
          })
          ..orderBy([(b) => OrderingTerm.desc(b.dateCreated)])
          ..limit(limit ?? DEFAULT_LIMIT))
        .watch();
  }

  Stream<List<Transaction>> watchAllCreditDebtTransactions(
      bool? isCredit, String? searchString) {
    final $CategoriesTable subCategories = alias(categories, 'subCategories');
    final query = select(transactions).join([
      innerJoin(
          categories, categories.categoryPk.equalsExp(transactions.categoryFk)),
      leftOuterJoin(subCategories,
          subCategories.categoryPk.equalsExp(transactions.subCategoryFk)),
    ])
      ..orderBy([
        OrderingTerm.desc(transactions.paid),
        OrderingTerm.desc(transactions.dateCreated),
      ])
      ..where(onlyShowTransactionBasedOnSearchQuery(
            transactions,
            searchString,
            withCategories: true,
            joinedWithSubcategoriesTable: subCategories,
            joinedWithObjectiveLoans: null,
          ) &
          (isCredit == null
              ? transactions.type.equals(TransactionSpecialType.credit.index) |
                  transactions.type.equals(TransactionSpecialType.debt.index)
              : isCredit
                  ? transactions.type
                      .equals(TransactionSpecialType.credit.index)
                  : transactions.type
                      .equals(TransactionSpecialType.debt.index)));
    return query.map((row) => row.readTable(transactions)).watch();
  }

  Stream<EarliestLatestDateTime?> watchEarliestLatestTransactionDateTime({
    required SearchFilters? searchFilters,
    bool? paid = true,
  }) {
    final query = select(transactions)
      ..where((t) =>
          (paid == null ? Constant(true) : t.paid.equals(paid)) &
          onlyShowIfFollowsSearchFilters(
            t,
            searchFilters,
            joinedWithSubcategoriesTable: null,
            joinedWithCategories: false,
            joinedWithBudgets: false,
            joinedWithObjectives: false,
            joinedWithObjectiveLoans: null,
          ))
      ..orderBy([(t) => OrderingTerm.asc(t.dateCreated)]);

    return query.watch().map((rows) {
      if (rows.isNotEmpty) {
        return EarliestLatestDateTime(
            earliest: rows.first.dateCreated, latest: rows.last.dateCreated);
      } else {
        return null;
      }
    });
  }

  Stream<List<TransactionWithCount>> getCommonTransactions() {
    // Database dates stored in seconds since epoch
    final int threeMonthsAgo =
        DateTime.now().subtract(Duration(days: 60)).millisecondsSinceEpoch ~/
            1000;

    return customSelect(
      // and name != \'\' (users may use subcategory transactions that are repeated, might not have a title)
      'SELECT *, COUNT(*) as "count" FROM transactions WHERE date_created >= $threeMonthsAgo and type IS NULL GROUP BY transactions.category_fk, transactions.name ORDER BY count DESC, MAX(date_created) DESC LIMIT 5',
      readsFrom: {transactions},
    ).watch().map((rows) {
      return rows
          .map((row) => TransactionWithCount(
                transaction: transactions.map(row.data),
                count: row.read<int>('count'),
              ))
          .toList();
    });
  }

  Stream<List<TransactionActivityLog>> watchAllTransactionActivityLog(
      {int? limit}) {
    final $CategoriesTable subCategories = alias(categories, 'subCategories');
    final $ObjectivesTable objectiveLoans = alias(objectives, 'objectiveLoans');

    final query = select(transactions).join([
      innerJoin(
          categories, categories.categoryPk.equalsExp(transactions.categoryFk)),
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
      ..limit(limit ?? DEFAULT_LIMIT)
      ..orderBy([OrderingTerm.desc(transactions.dateTimeModified)]);

    return query.watch().map((rows) => rows.map((row) {
          return TransactionActivityLog(
            dateTime:
                row.readTable(transactions).dateTimeModified ?? DateTime.now(),
            transaction: row.readTable(transactions),
            transactionWithCategory: TransactionWithCategory(
              category: row.readTable(categories),
              transaction: row.readTable(transactions),
              budget: row.readTableOrNull(budgets),
              objective: row.readTableOrNull(objectives),
              subCategory: row.readTableOrNull(subCategories),
              objectiveLoan: row.readTableOrNull(objectiveLoans),
            ),
          );
        }).toList());
  }

  Stream<List<TransactionActivityLog>> watchAllTransactionDeleteActivityLog(
      {int? limit}) {
    final query = select(deleteLogs)
      ..where((l) => l.type.equals(DeleteLogType.Transaction.index))
      ..limit(limit ?? DEFAULT_LIMIT)
      ..orderBy([(t) => OrderingTerm.desc(deleteLogs.dateTimeModified)]);

    return query.watch().map((rows) => rows.map((DeleteLog row) {
          Transaction? transaction =
              getTransactionFromRecentlyDeleted(row.entryPk);
          return TransactionActivityLog(
            dateTime: row.dateTimeModified,
            deleteLog: row,
            transaction: transaction,
          );
        }).toList());
  }

  Transaction cleanseTransactionForLongTermLoan(Transaction transaction) {
    if (transaction.objectiveLoanFk != null) {
      transaction = transaction.copyWith(objectiveFk: Value(null));
      if (transaction.type == TransactionSpecialType.credit ||
          transaction.type == TransactionSpecialType.debt) {
        transaction = transaction.copyWith(type: Value(null));
      }
    }
    if (transaction.objectiveFk != null) {
      transaction = transaction.copyWith(objectiveLoanFk: Value(null));
    }
    if (transaction.type == TransactionSpecialType.credit ||
        transaction.type == TransactionSpecialType.debt) {
      transaction = transaction.copyWith(objectiveLoanFk: Value(null));
    }
    return transaction;
  }

  // create or update a new transaction
  Future<int?>? createOrUpdateTransaction(
    Transaction transaction, {
    bool insert = false,
    Transaction? originalTransaction,
  }) async {
    double maxAmount = 999999999999;
    if (transaction.amount >= maxAmount)
      transaction = transaction.copyWith(amount: maxAmount);
    else if (transaction.amount <= -maxAmount)
      transaction = transaction.copyWith(amount: -maxAmount);

    if (transaction.amount == double.infinity ||
        transaction.amount == double.negativeInfinity ||
        transaction.amount.isNaN) {
      return null;
    }

    transaction = transaction.copyWith(
      name: transaction.name.trim(),
      // Don't trim the note since the note can contain links
      // To make a parsed link, user needs to add space afterwards and we want to save this
      //note: transaction.note.trim(),
    );

    if (transaction.type == TransactionSpecialType.credit) {
      transaction = transaction.copyWith(
          income: false, amount: transaction.amount.abs() * -1);
    } else if (transaction.type == TransactionSpecialType.debt) {
      transaction =
          transaction.copyWith(income: true, amount: transaction.amount.abs());
    }

    // Preserve order of balance correction transaction
    // Negative entries at 30 seconds on the minute
    // Positive entries at 31 seconds on the minute
    if (transaction.categoryFk == "0") {
      if (transaction.amount < 0) {
        transaction = transaction.copyWith(
            dateCreated: transaction.dateCreated
                .copyWith(second: 30, millisecond: 0, microsecond: 0));
      } else if (transaction.amount > 0) {
        transaction = transaction.copyWith(
            dateCreated: transaction.dateCreated
                .copyWith(second: 31, millisecond: 0, microsecond: 0));
      }
    }

    // we are saying we still need this category! - for syncing
    try {
      TransactionCategory categoryInUse =
          await getCategoryInstance(transaction.categoryFk);

      // Somehow a subcategory got selected as the main category!
      // Lets swap them - otherwise the wandering transactions algorithm will delete it!
      if (categoryInUse.mainCategoryPk != null) {
        transaction = transaction.copyWith(
          categoryFk: categoryInUse.mainCategoryPk,
          subCategoryFk: Value(transaction.categoryFk),
        );
        categoryInUse = await getCategoryInstance(transaction.categoryFk);
      }

      await createOrUpdateCategory(
        categoryInUse.copyWith(dateTimeModified: Value(DateTime.now())),
      );
    } catch (e) {
      throw ("category-no-longer-exists");
    }

    // we are saying we still need this subcategory! - for syncing
    if (transaction.subCategoryFk != null) {
      try {
        TransactionCategory subCategoryInUse =
            await getCategoryInstance(transaction.subCategoryFk!);
        await createOrUpdateCategory(
          subCategoryInUse.copyWith(dateTimeModified: Value(DateTime.now())),
        );
      } catch (e) {
        print("subcategory no longer exists");
        transaction = transaction.copyWith(subCategoryFk: Value(null));
      }
    }

    // Restrict transaction details when added to long term loan
    transaction = cleanseTransactionForLongTermLoan(transaction);

    transaction = transaction.copyWith(dateTimeModified: Value(DateTime.now()));
    TransactionsCompanion companionToInsert = transaction.toCompanion(true);

    if (insert) {
      // Use auto incremented ID when inserting
      companionToInsert =
          companionToInsert.copyWith(transactionPk: Value.absent());
    }

    if (insert == false && transaction.methodAdded == MethodAdded.preview) {
      companionToInsert = companionToInsert.copyWith(methodAdded: Value(null));
    }

    return into(transactions)
        .insert((companionToInsert), mode: InsertMode.insertOrReplace);
  }

  Future changeTransactionsTitle(
      List<Transaction> transactionsToUpdate, String title) async {
    List<Transaction> transactionsInserting = [];
    for (Transaction transaction in transactionsToUpdate) {
      transactionsInserting.add(transaction.copyWith(
          name: title, dateTimeModified: Value(DateTime.now())));
    }
    await updateBatchTransactionsOnly(transactionsInserting);
  }

  Future updateDateTimeCreatedOfTransactions(
      List<Transaction> transactionsToUpdate, DateTime dateCreated) async {
    List<Transaction> allTransactionsToUpdate = [];
    int secondOffset = 0;
    // Apply second offset so transactions don't switch when they are edited and have exact same date
    for (Transaction transaction in transactionsToUpdate) {
      allTransactionsToUpdate.add(transaction.copyWith(
        dateCreated: dateCreated.add(Duration(seconds: secondOffset)),
        dateTimeModified: Value(DateTime.now()),
      ));
      secondOffset++;
    }
    await updateBatchTransactionsOnly(allTransactionsToUpdate);
  }

  // Created within a second, is of the opposite polarity
  // category type of balance transaction
  // Is not the current balance transaction
  Future<Transaction?> getCloselyRelatedBalanceCorrectionTransaction(
      Transaction originalBalanceCorrection) async {
    bool isOtherIncome = !originalBalanceCorrection.income;
    DateTime otherDateTime = originalBalanceCorrection.dateCreated;
    try {
      // In the future can take advantage of pairedTransactionFk!
      Transaction? pairedTransaction = await (select(transactions)
            ..where((t) =>
                t.pairedTransactionFk
                    .equals(originalBalanceCorrection.transactionPk) |
                t.transactionPk.equals(
                    originalBalanceCorrection.pairedTransactionFk ?? "")))
          .getSingleOrNull();
      if (pairedTransaction != null) {
        print("Found related transaction with pairing!");
        return pairedTransaction;
      }

      return (await (select(transactions)
                ..where(
                  (t) =>
                      t.categoryFk.equals("0") &
                      evaluateIfNull(
                        t.type
                            .equals(originalBalanceCorrection.type?.index ?? 0),
                        originalBalanceCorrection.type?.index,
                        true,
                      ) &
                      t.transactionPk
                          .equals(originalBalanceCorrection.transactionPk)
                          .not() &
                      t.income.equals(isOtherIncome) &
                      t.dateCreated.isBetweenValues(
                        DateTime(
                          otherDateTime.year,
                          otherDateTime.month,
                          otherDateTime.day,
                          otherDateTime.hour,
                          otherDateTime.minute,
                          otherDateTime.second - 1,
                        ),
                        DateTime(
                          otherDateTime.year,
                          otherDateTime.month,
                          otherDateTime.day,
                          otherDateTime.hour,
                          otherDateTime.minute,
                          otherDateTime.second + 1,
                        ),
                      ),
                ))
              .get())
          .firstOrNull;
    } catch (e) {
      print("No relating transfer transaction found");
    }
    return null;
  }

  // This corresponds to the logic set out when adding a transaction
  // A comparison is made with what fields are replaced
  Future updateCloselyRelatedBalanceTransfer(
    AllWallets allWallets,
    Transaction originalBalanceCorrection,
    Transaction closeBalanceCorrection,
  ) async {
    closeBalanceCorrection = originalBalanceCorrection.copyWith(
      // Don't change the paired transactionFk either
      pairedTransactionFk: Value(closeBalanceCorrection.pairedTransactionFk),
      transactionPk: closeBalanceCorrection.transactionPk,
      walletFk: closeBalanceCorrection.walletFk,
      name: closeBalanceCorrection.name,
      note: closeBalanceCorrection.note,
      income: closeBalanceCorrection.income,
      objectiveFk: Value(closeBalanceCorrection.objectiveFk),
      objectiveLoanFk: Value(closeBalanceCorrection.objectiveLoanFk),
      amount: originalBalanceCorrection.amount.abs() *
          double.parse(
            (closeBalanceCorrection.income
                    ? getAmountRatioWalletTransferTo(
                        allWallets,
                        closeBalanceCorrection.walletFk,
                        enteredAmountWalletPk:
                            originalBalanceCorrection.walletFk,
                      )
                    : getAmountRatioWalletTransferFrom(
                        allWallets,
                        closeBalanceCorrection.walletFk,
                        enteredAmountWalletPk:
                            originalBalanceCorrection.walletFk,
                      ))
                .toString(),
          ),
    );
    print(closeBalanceCorrection);
    return await createOrUpdateTransaction(closeBalanceCorrection,
        insert: false);
  }

  //delete transaction given key
  Future deleteTransaction(String transactionPk) async {
    await createDeleteLog(DeleteLogType.Transaction, transactionPk);
    return (delete(transactions)
          ..where((t) => t.transactionPk.equals(transactionPk)))
        .go();
  }

  Future deleteTransactions(List<String> transactionPks) async {
    await createDeleteLogs(DeleteLogType.Transaction, transactionPks);
    return (delete(transactions)
          ..where((t) => t.transactionPk.isIn(transactionPks)))
        .go();
  }

  // transactions not belonging to a category should be deleted
  Future<bool> deleteWanderingTransactions() async {
    List<TransactionCategory> allCategories = await getAllCategories();
    List<String> categoryPks =
        allCategories.map((category) => category.categoryPk).toList();
    List<Transaction> wanderingTransactions = await (select(transactions)
          ..where((t) => t.categoryFk.isNotIn(categoryPks)))
        .get();
    for (Transaction transaction in wanderingTransactions) {
      await deleteTransaction(transaction.transactionPk);
    }
    if (wanderingTransactions.isNotEmpty) {
      print(
          "Deleted wandering transactions (transactions without an existing category)");
    }
    return true;
  }

  Future<int> fixTransactionPolarity() async {
    List<Transaction> allTransactions = await (select(transactions)).get();
    List<Transaction> transactionsToUpdate = [];
    for (Transaction transaction in allTransactions) {
      double newAmount =
          transaction.amount.abs() * (transaction.income ? 1 : -1);
      if (transaction.amount != newAmount)
        transactionsToUpdate.add(transaction.copyWith(
            amount: newAmount, dateTimeModified: Value(DateTime.now())));
    }
    await updateBatchTransactionsOnly(transactionsToUpdate);
    return transactionsToUpdate.length;
  }
}
