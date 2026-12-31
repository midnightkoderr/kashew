part of 'tables.dart';

// The conditions that queries combine to choose which transactions to include.
extension TransactionFilterQueries on FinanceDatabase {
  Expression<bool> isOnDay(
      GeneratedColumn<DateTime> dateColumn, DateTime date) {
    return dateColumn.isBetweenValues(date.justDay(),
        date.justDay(dayOffset: 1).subtract(Duration(milliseconds: 1)));
  }

  // Every card purchase with what is still owed after payments cleared the
  // purchases before it, the same rule as CreditCards.borrowed
  static const String _cardPurchasesOwed = """
    SELECT card_t.transaction_pk, card_t.wallet_fk, card_t.amount,
      card_t.category_fk, card_t.type, card_t.objective_loan_fk,
      ROUND(
        -SUM(card_t.amount) OVER (PARTITION BY card_t.wallet_fk)
        + COALESCE(SUM(MIN(card_t.amount, 0)) OVER (
            PARTITION BY card_t.wallet_fk
            ORDER BY card_t.category_fk = '0', card_t.date_created DESC,
              card_t.transaction_pk DESC
            ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING), 0),
        card_w.decimals) AS owed_left
    FROM transactions card_t
    INNER JOIN wallets card_w ON card_w.wallet_pk = card_t.wallet_fk
    WHERE card_w.is_credit = 1 AND card_t.paid = 1""";

  // Bought with a credit card and not paid back yet. The same transactions get
  // the label Borrowed, see TransactionEntryTag
  Expression<bool> isBorrowedCardPurchase($TransactionsTable tbl) {
    return CustomExpression<bool>(
      """"${tbl.aliasedName}"."transaction_pk" IN (
        SELECT transaction_pk FROM ($_cardPurchasesOwed)
        WHERE amount < 0 AND owed_left > 0 AND category_fk <> '0'
          AND objective_loan_fk IS NULL
          AND (type IS NULL OR type <> ${TransactionSpecialType.credit.index}))""",
      watchedTables: [transactions, wallets],
    );
  }

  // The total of borrowed money of one card. Loans are saved as a positive
  // amount and purchases as a negative one. Of the purchase that is partly paid
  // only the rest counts, there is never more than one of those.
  Expression<double> _totalBorrowedWithCard(
      $TransactionsTable tbl, String walletPk) {
    final String amount = '"${tbl.aliasedName}"."amount"';
    final String partlyPaid = """
      FROM ($_cardPurchasesOwed)
      WHERE wallet_fk = '${walletPk.replaceAll("'", "''")}'
        AND amount < 0 AND owed_left > 0 AND owed_left < -amount""";
    final Expression<double> owed = CustomExpression<double>(
      """CASE "${tbl.aliasedName}"."transaction_pk"
        WHEN (SELECT transaction_pk $partlyPaid)
        THEN (SELECT owed_left $partlyPaid)
        ELSE -$amount END""",
      watchedTables: [transactions, wallets],
    );
    return CaseWhenExpression<double>(
      cases: [CaseWhen(isBorrowedCardPurchase(tbl), then: owed)],
      orElse: tbl.amount,
    ).sum();
  }

  Expression<bool> onlyShowIfFollowsSearchFilters(
    $TransactionsTable tbl,
    SearchFilters? searchFilters, {
    required $CategoriesTable? joinedWithSubcategoriesTable,
    required $ObjectivesTable? joinedWithObjectiveLoans,
    required bool joinedWithCategories,
    required bool joinedWithBudgets,
    required bool joinedWithObjectives,
  }) {
    if (searchFilters == null) return Constant(true);

    Expression<bool> isInWalletPks =
        onlyShowBasedOnWalletFks(tbl, searchFilters.walletPks);
    Expression<bool> isInCategoryPks =
        onlyShowBasedOnCategoryFks(tbl, searchFilters.categoryPks, null);
    Expression<bool> isInSubcategoryPks =
        onlyShowBasedOnSubcategoryFks(tbl, searchFilters.subcategoryPks);
    Expression<bool> isInBudgetPks =
        onlyShowBasedOnBudgetFks(tbl, searchFilters.budgetPks);
    Expression<bool> isInExcludedBudgetPks =
        onlyShowBasedOnExcludedBudgetFks(tbl, searchFilters.excludedBudgetPks);
    Expression<bool> isInObjectivePks =
        onlyShowBasedOnObjectiveFks(tbl, searchFilters.objectivePks);
    Expression<bool> isInObjectiveLoanPks =
        onlyShowBasedOnObjectiveLoanFks(tbl, searchFilters.objectiveLoanPks);

    Expression<bool> isBalanceCorrectionAnd =
        searchFilters.categoryPks.contains("0")
            ? Constant(true)
            : tbl.categoryFk.equals("0").not();
    Expression<bool> isNotLoan = tbl.objectiveLoanFk.isNull() &
        tbl.type.isNotInValues(
            [TransactionSpecialType.credit, TransactionSpecialType.debt]);
    Expression<bool> isIncome = searchFilters.expenseIncome.length <= 0
        ? Constant(true)
        : searchFilters.expenseIncome.contains(ExpenseIncome.income)
            ? isIncomeSide(tbl) & isBalanceCorrectionAnd & isNotLoan
            : Constant(false);
    Expression<bool> isExpense = searchFilters.expenseIncome.length <= 0
        ? Constant(true)
        : searchFilters.expenseIncome.contains(ExpenseIncome.expense)
            ? isExpenseSide(tbl) & isBalanceCorrectionAnd & isNotLoan
            : Constant(false);
    Expression<bool> isPositiveCashFlow =
        searchFilters.positiveCashFlow == true ||
                searchFilters.positiveCashFlow == false
            ? tbl.income.equals(searchFilters.positiveCashFlow == true)
            : Constant(true);

    Expression<bool> isPaid = searchFilters.paidStatus.length <= 0
        ? Constant(true)
        : searchFilters.paidStatus.contains(PaidStatus.paid)
            ? tbl.paid.equals(true) &
                tbl.type.isNotNull() &
                tbl.type.isNotInValues([
                  TransactionSpecialType.debt,
                  TransactionSpecialType.credit
                ])
            : Constant(false);
    Expression<bool> isNotPaid = searchFilters.paidStatus.length <= 0
        ? Constant(true)
        : searchFilters.paidStatus.contains(PaidStatus.notPaid)
            ? tbl.paid.equals(false) &
                tbl.type.isNotNull() &
                tbl.type.isNotInValues([
                  TransactionSpecialType.debt,
                  TransactionSpecialType.credit
                ])
            : Constant(false);
    Expression<bool> isSkippedPaid = searchFilters.paidStatus.length <= 0
        ? Constant(true)
        : searchFilters.paidStatus.contains(PaidStatus.skipped)
            ? tbl.skipPaid.equals(true) & tbl.type.isNotNull()
            : Constant(false);

    Expression<bool> isLongTermLoanBorrowed = Constant(false);
    Expression<bool> isLongTermLoanLent = Constant(false);
    Expression<bool> isCardPurchaseBorrowed = Constant(false);
    if (searchFilters.transactionTypes
        .contains(TransactionSpecialType.credit)) {
      if (joinedWithObjectiveLoans != null)
        isLongTermLoanLent =
            tbl.objectiveLoanFk.isNotNull() & joinedWithObjectiveLoans.income;
      else
        isLongTermLoanLent = tbl.objectiveLoanFk.isNotNull() & tbl.income.not();
    }
    if (searchFilters.transactionTypes.contains(TransactionSpecialType.debt)) {
      isCardPurchaseBorrowed = isBorrowedCardPurchase(tbl);
      if (joinedWithObjectiveLoans != null)
        isLongTermLoanBorrowed = tbl.objectiveLoanFk.isNotNull() &
            joinedWithObjectiveLoans.income.not();
      else
        isLongTermLoanBorrowed = tbl.objectiveLoanFk.isNotNull() & tbl.income;
    }
    Expression<bool> isTransactionType =
        searchFilters.transactionTypes.length > 0
            ? tbl.type.isInValues(searchFilters.transactionTypes) |
                isLongTermLoanLent |
                isLongTermLoanBorrowed |
                isCardPurchaseBorrowed
            : Constant(true);

    Expression<bool> includeShared =
        searchFilters.budgetTransactionFilters.length <= 0
            ? Constant(true)
            : searchFilters.budgetTransactionFilters.contains(
                        BudgetTransactionFilters.sharedToOtherBudget) ==
                    true
                ? tbl.sharedKey.isNotNull()
                : Constant(false);

    Expression<bool> includeAdded = searchFilters
                .budgetTransactionFilters.length <=
            0
        ? Constant(true)
        : searchFilters.budgetTransactionFilters
                    .contains(BudgetTransactionFilters.addedToOtherBudget) ==
                true
            ? tbl.sharedReferenceBudgetPk.isNotNull() & tbl.sharedKey.isNull()
            : Constant(false);

    Expression<bool> isMethodAdded =
        onlyShowBasedOnMethodAdded(tbl, searchFilters.methodAdded);

    Expression<bool> isInAmountRange = searchFilters.amountRange != null
        ? tbl.amount
                .isBiggerOrEqualValue(searchFilters.amountRange?.start ?? 0) &
            tbl.amount
                .isSmallerOrEqualValue(searchFilters.amountRange?.end ?? 0)
        : Constant(true);

    Expression<bool> isInDateTimeRange = onlyShowBasedOnTimeRange(
        tbl,
        searchFilters.dateTimeRange?.start,
        searchFilters.dateTimeRange?.end,
        null);

    String searchQuery = searchFilters.searchQuery ?? "";
    Expression<bool> isInQuery = onlyShowTransactionBasedOnSearchQuery(
      tbl,
      searchQuery,
      withCategories: joinedWithCategories,
      joinedWithSubcategoriesTable: joinedWithSubcategoriesTable,
      joinedWithObjectiveLoans: joinedWithObjectiveLoans,
      withBudgets: joinedWithBudgets,
      withObjectives: joinedWithObjectives,
    );

    Expression<bool> isInTitleContains =
        searchFilters.titleContains == null || searchFilters.titleContains == ""
            ? Constant(true)
            : Constant(false);

    if (searchFilters.titleContains != null) {
      String stringToSplit = searchFilters.titleContains ?? "";
      if (stringToSplit.endsWith(",")) {
        stringToSplit = stringToSplit.substring(0, stringToSplit.length - 1);
      }
      for (String titleContain in stringToSplit.split(", ")) {
        isInTitleContains |=
            tbl.name.collate(Collate.noCase).like("%" + titleContain + "%");
      }
    }

    String? noteContains = searchFilters.noteContains;
    Expression<bool> isInNoteContains = noteContains == null
        ? Constant(true)
        : tbl.note.collate(Collate.noCase).like("%" + noteContains + "%");

    return isInWalletPks &
        isInCategoryPks &
        isInSubcategoryPks &
        isInBudgetPks &
        isInExcludedBudgetPks &
        isInObjectivePks &
        isInObjectiveLoanPks &
        isInQuery &
        (isIncome | isExpense) &
        isPositiveCashFlow &
        (isPaid | isNotPaid | isSkippedPaid) &
        isInDateTimeRange &
        isTransactionType &
        (includeShared | includeAdded) &
        isInAmountRange &
        isMethodAdded &
        isInTitleContains &
        isInNoteContains;
  }

  Expression<bool> onlyShowTransactionBasedOnSearchQuery(
    $TransactionsTable tbl,
    String? searchQuery, {
    required bool withCategories,
    required $CategoriesTable? joinedWithSubcategoriesTable,
    required $ObjectivesTable? joinedWithObjectiveLoans,
    bool? withBudgets,
    bool? withObjectives,
  }) {
    // If withCategories if true, you will need to use a join with categories!
    return searchQuery == "" || searchQuery == null
        ? Constant(true)
        : (withCategories == true
                ? categories.name
                    .collate(Collate.noCase)
                    .like("%" + searchQuery + "%")
                : Constant(false)) |
            (joinedWithSubcategoriesTable != null
                ? joinedWithSubcategoriesTable.name
                    .collate(Collate.noCase)
                    .like("%" + searchQuery + "%")
                : Constant(false)) |
            (withBudgets == true
                ? budgets.name
                    .collate(Collate.noCase)
                    .like("%" + searchQuery + "%")
                : Constant(false)) |
            (withObjectives == true
                ? objectives.name
                    .collate(Collate.noCase)
                    .like("%" + searchQuery + "%")
                : Constant(false)) |
            (joinedWithObjectiveLoans != null
                ? joinedWithObjectiveLoans.name
                    .collate(Collate.noCase)
                    .like("%" + searchQuery + "%")
                : Constant(false)) |
            tbl.name.collate(Collate.noCase).like("%" + searchQuery + "%") |
            tbl.note.collate(Collate.noCase).like("%" + searchQuery + "%") |
            onlyShowIfSearchQueryDateIsDate(searchQuery, tbl) |
            onlyShowIfSearchQueryAmount(searchQuery, tbl.amount);
  }

  Expression<bool> onlyShowIfSearchQueryAmount(
      String searchQuery, GeneratedColumn<num> amount) {
    (double, double)? bounds = parseSearchQueryForAmountText(searchQuery);
    if (bounds == null) return Constant(false);
    double lowerBound = bounds.$1;
    double upperBound = bounds.$2;

    final Expression<bool> condition =
        (amount.isBiggerOrEqualValue(lowerBound.abs()) &
                amount.isSmallerThanValue(upperBound.abs())) |
            (amount.isSmallerOrEqualValue(-lowerBound.abs()) &
                amount.isBiggerThanValue(-upperBound.abs()));

    return condition;
  }

  Expression<bool> onlyShowIfSearchQueryDateIsDate(
      String searchQuery, $TransactionsTable tbl) {
    return Expression.or([
      for (DateTimeRange dateTimeRange
          in createDateTimeRanges(parseSearchQueryForDateTimeText(searchQuery)))
        onlyShowBasedOnTimeRange(
            tbl, dateTimeRange.start, dateTimeRange.end, null)
    ]);
  }

  Expression<bool> onlyShowIfFollowsFilters(
    $TransactionsTable tbl, {
    required Budget? budget,
    required List<BudgetTransactionFilters>? budgetTransactionFilters,
    required List<String>? memberTransactionFilters,
  }) {
    Expression<bool> memberIncluded = memberTransactionFilters == null
        ? Constant(true)
        : (tbl.sharedKey.isNotNull() &
                tbl.transactionOwnerEmail.isIn(memberTransactionFilters) |
            tbl.sharedKey.isNull());

    Expression<bool> includeShared = budgetTransactionFilters
                ?.contains(BudgetTransactionFilters.sharedToOtherBudget) ==
            false
        ? Constant(
              isFilterSelectedWithDefaults(budgetTransactionFilters,
                  BudgetTransactionFilters.sharedToOtherBudget),
            ) |
            (tbl.sharedKey.isNull())
        : Constant(true);

    Expression<bool> includeAdded = budgetTransactionFilters
                ?.contains(BudgetTransactionFilters.addedToOtherBudget) ==
            false
        ? Constant(
              isFilterSelectedWithDefaults(budgetTransactionFilters,
                  BudgetTransactionFilters.addedToOtherBudget),
            ) |
            (tbl.sharedReferenceBudgetPk.isNull() | tbl.sharedKey.isNotNull())
        : Constant(true);

    Expression<bool> includeIncome = budgetTransactionFilters
                ?.contains(BudgetTransactionFilters.includeIncome) ==
            false
        ? Constant(
              isFilterSelectedWithDefaults(budgetTransactionFilters,
                  BudgetTransactionFilters.includeIncome),
            ) |
            (budget?.income == true ? isIncomeSide(tbl) : isExpenseSide(tbl))
        : Constant(true);

    Expression<bool> includeDebtAndCredit = budgetTransactionFilters
                ?.contains(BudgetTransactionFilters.includeDebtAndCredit) ==
            false
        ? Constant(
              isFilterSelectedWithDefaults(budgetTransactionFilters,
                  BudgetTransactionFilters.includeDebtAndCredit),
            ) |
            (((tbl.type.isNotIn([
                      TransactionSpecialType.credit.index,
                      TransactionSpecialType.debt.index
                    ]) |
                    tbl.type.isNull()) &
                (tbl.objectiveLoanFk.isNull())))
        : Constant(true);

    Expression<bool> includeAddedToObjective = budgetTransactionFilters
                ?.contains(BudgetTransactionFilters.addedToObjective) ==
            false
        ? Constant(
              isFilterSelectedWithDefaults(budgetTransactionFilters,
                  BudgetTransactionFilters.addedToObjective),
            ) |
            (tbl.objectiveFk.isNull())
        : Constant(true);

    Expression<bool> includeBalanceCorrection = budgetTransactionFilters
                ?.contains(BudgetTransactionFilters.includeBalanceCorrection) ==
            false
        ? Constant(
              isFilterSelectedWithDefaults(budgetTransactionFilters,
                  BudgetTransactionFilters.includeBalanceCorrection),
            ) |
            (tbl.categoryFk.equals("0").not())
        : Constant(true);

    return memberIncluded &
        includeShared &
        includeAdded &
        includeIncome &
        includeDebtAndCredit &
        includeAddedToObjective &
        includeBalanceCorrection;
  }

  Expression<bool> isInCategory(
      tbl, List<String>? categoryFks, List<String>? categoryFksExclude) {
    if ((categoryFks ?? []).length <= 0) categoryFks = null;
    if ((categoryFksExclude ?? []).length <= 0) categoryFksExclude = null;
    return categoryFks == null && categoryFksExclude == null
        ? tbl.categoryFk.isNotNull()
        : categoryFks != null && categoryFksExclude == null
            ? tbl.categoryFk.isIn(categoryFks)
            : categoryFks == null && categoryFksExclude != null
                ? tbl.categoryFk.isNotIn(categoryFksExclude)
                : tbl.categoryFk.isIn(categoryFks ?? []) &
                    tbl.categoryFk.isNotIn(categoryFksExclude ?? []);
  }

  bool isInCategoryCheck(String categoryFk, List<String>? categoryFks,
      List<String>? categoryFksExclude) {
    if ((categoryFks ?? []).length <= 0) categoryFks = null;
    if ((categoryFksExclude ?? []).length <= 0) categoryFksExclude = null;
    return categoryFks == null && categoryFksExclude == null
        ? true
        : categoryFks != null && categoryFksExclude == null
            ? categoryFks.contains(categoryFk)
            : categoryFks == null && categoryFksExclude != null
                ? categoryFksExclude.contains(categoryFk) == false
                : (categoryFks ?? []).contains(categoryFk) &&
                    (categoryFksExclude ?? []).contains(categoryFk) == false;
  }

  Expression<bool> onlyShowIfMember($TransactionsTable tbl, String? member) {
    return (member != null
        ? tbl.transactionOwnerEmail.equals(member)
        : Constant(true));
  }

  // A refund is stored as income (it adds money to the account) but it reduces
  // spending, so it counts on the expense side of every total: expenses are
  // negative and a refund is positive, so summing them nets the refund out.
  Expression<bool> isExpenseSide($TransactionsTable tbl) {
    return tbl.income.equals(false) |
        tbl.type.equalsNullable(TransactionSpecialType.refund.index);
  }

  Expression<bool> isIncomeSide($TransactionsTable tbl) {
    return tbl.income.equals(true) &
        (tbl.type.isNull() |
            tbl.type
                .equalsNullable(TransactionSpecialType.refund.index)
                .not());
  }

  Expression<bool> onlyShowBasedOnIncome($TransactionsTable tbl, bool? income) {
    return (income == null
        ? Constant(true)
        : income
            ? isIncomeSide(tbl)
            : isExpenseSide(tbl));
  }

  Expression<bool> onlyShowBasedOnIncomeObjective(
      $ObjectivesTable tbl, bool? income) {
    return (income != null ? tbl.income.equals(income) : Constant(true));
  }

  // Balance correction category has pk "0"
  // We also want to include these transactions if isIncome is null (total net spending)
  Expression<bool> onlyShowIfNotBalanceCorrection(
      $TransactionsTable tbl, bool? isIncome) {
    return ((tbl.categoryFk.equals("0").not()) |
        (isIncome == null ? Constant(true) : Constant(false)));
  }

  // If followCustomPeriodCycle is true, cycleSettingsExtension should always be passed in a value!
  Expression<bool> onlyShowIfFollowCustomPeriodCycle(
    $TransactionsTable tbl,
    bool followCustomPeriodCycle, {
    String cycleSettingsExtension = "",
    DateTimeRange? forcedDateTimeRange,
  }) {
    if (forcedDateTimeRange != null) {
      return onlyShowBasedOnTimeRange(
          tbl, forcedDateTimeRange.start, forcedDateTimeRange.end, null,
          allTime: false);
    }
    CycleType selectedPeriodType = CycleType.values[
        appStateSettings["selectedPeriodCycleType" + cycleSettingsExtension] ??
            0];
    if (followCustomPeriodCycle == false) {
      return Constant(true);
    } else if (selectedPeriodType == CycleType.allTime) {
      return Constant(true);
    } else if (selectedPeriodType == CycleType.cycle) {
      DateTimeRange budgetRange = getCycleDateTimeRange(cycleSettingsExtension);
      DateTime startDate = budgetRange.start.justDay();
      DateTime endDate = budgetRange.end.justDay();
      return onlyShowBasedOnTimeRange(tbl, startDate, endDate, null,
          allTime: false);
    } else if (selectedPeriodType == CycleType.pastDays) {
      DateTime startDate =
          getStartDateOfSelectedCustomPeriod(cycleSettingsExtension) ??
              DateTime.now();
      DateTime? endDate =
          getEndDateOfSelectedCustomPeriod(cycleSettingsExtension);
      return onlyShowBasedOnTimeRange(tbl, startDate, endDate, null);
    } else if (selectedPeriodType == CycleType.dateRange) {
      DateTime startDate =
          getStartDateOfSelectedCustomPeriod(cycleSettingsExtension) ??
              DateTime.now();
      DateTime? endDate =
          getEndDateOfSelectedCustomPeriod(cycleSettingsExtension);
      if (endDate != null) {
        return onlyShowBasedOnTimeRange(tbl, startDate, endDate, null,
            allTime: false);
      } else {
        return tbl.dateCreated.isBiggerOrEqualValue(startDate);
      }
    }
    return Constant(true);
  }

  Expression<bool> onlyShowBasedOnCategoryFks($TransactionsTable tbl,
      List<String>? categoryFks, List<String>? categoryFksExclude) {
    return isInCategory(tbl, categoryFks, categoryFksExclude);
  }

  Expression<bool> onlyShowBasedOnExcludedCategoryFks(
      $TransactionsTable tbl, List<String>? categoryFksExclude) {
    return isInCategory(tbl, null, categoryFksExclude);
  }

  Expression<bool> onlyShowBasedOnSubcategoryFks(
      $TransactionsTable tbl, List<String>? subCategoryFks) {
    return subCategoryFks == null
        ? tbl.subCategoryFk.isNull()
        : subCategoryFks.isEmpty
            ? Constant(true)
            : tbl.subCategoryFk.isIn(subCategoryFks);
  }

  Expression<bool> onlyShowBasedOnWalletFks(
      $TransactionsTable tbl, List<String>? walletFks) {
    return (walletFks != null && walletFks.length > 0
        ? tbl.walletFk.isIn(walletFks)
        : Constant(true));
  }

  Expression<bool> onlyShowBasedOnMethodAdded(
      $TransactionsTable tbl, List<MethodAdded?>? methodAdded) {
    return (methodAdded != null && methodAdded.length > 0
        ? tbl.methodAdded.isInValues(methodAdded)
        : Constant(true));
  }

  Expression<bool> onlyShowBasedOnBudgetFks(
      $TransactionsTable tbl, List<String?>? budgetFks) {
    return budgetFks != null && budgetFks.contains(null) && budgetFks.length > 1
        ? tbl.sharedReferenceBudgetPk
                .isIn(budgetFks.map((value) => value ?? "0").toList()) |
            tbl.sharedReferenceBudgetPk.isNull()
        : (budgetFks ?? []).contains(null)
            ? tbl.sharedReferenceBudgetPk.isNull()
            : (budgetFks != null && budgetFks.length > 0
                ? tbl.sharedReferenceBudgetPk
                    .isIn(budgetFks.map((value) => value ?? "0").toList())
                : Constant(true));
  }

  Expression<bool> onlyShowBasedOnExcludedBudgetFks(
      $TransactionsTable tbl, List<String>? excludedBudgetFks) {
    Expression<bool> result = Constant(true);
    for (String excludedBudgetFk in excludedBudgetFks ?? []) {
      result = result & tbl.budgetFksExclude.contains(excludedBudgetFk);
    }
    return result;
  }

  Expression<bool> onlyShowBasedOnObjectiveFks(
      $TransactionsTable tbl, List<String?>? objectiveFks) {
    return objectiveFks != null &&
            objectiveFks.contains(null) &&
            objectiveFks.length > 1
        ? tbl.objectiveFk
                .isIn(objectiveFks.map((value) => value ?? "0").toList()) |
            tbl.objectiveFk.isNull()
        : (objectiveFks ?? []).contains(null)
            ? tbl.objectiveFk.isNull()
            : (objectiveFks != null && objectiveFks.length > 0
                ? tbl.objectiveFk
                    .isIn(objectiveFks.map((value) => value ?? "0").toList())
                : Constant(true));
  }

  Expression<bool> onlyShowBasedOnObjectiveLoanFks(
      $TransactionsTable tbl, List<String?>? objectiveLoanFks) {
    final isNotLoanTransaction = tbl.objectiveLoanFk.isNull() &
        (tbl.type.isNull() |
            (tbl.type
                    .equalsNullable(TransactionSpecialType.credit.index)
                    .not() &
                tbl.type
                    .equalsNullable(TransactionSpecialType.debt.index)
                    .not()));

    return objectiveLoanFks != null &&
            objectiveLoanFks.contains(null) &&
            objectiveLoanFks.length > 1
        ? tbl.objectiveLoanFk
                .isIn(objectiveLoanFks.map((value) => value ?? "0").toList()) |
            isNotLoanTransaction
        : (objectiveLoanFks ?? []).contains(null)
            ? isNotLoanTransaction
            : (objectiveLoanFks != null && objectiveLoanFks.length > 0
                ? tbl.objectiveLoanFk.isIn(
                    objectiveLoanFks.map((value) => value ?? "0").toList())
                : Constant(true));
  }

  // Start date is in the past
  // End date is in the future
  // Start -> End
  Expression<bool> onlyShowBasedOnTimeRange($TransactionsTable tbl,
      DateTime? startDate, DateTime? endDate, Budget? budget,
      {bool? allTime = false}) {
    return (budget != null &&
            // Only if an Added only, Custom budget -> show all transactions belonging to it, even if outside the date range
            (budget.addedTransactionsOnly == true &&
                budget.sharedKey == null &&
                budget.reoccurrence == BudgetReoccurence.custom)
        ? Constant(true)
        : (allTime == true || (startDate == null && endDate == null)
            ? Constant(true)
            : startDate == null && endDate != null
                ? isOnDay(transactions.dateCreated, endDate) |
                    transactions.dateCreated.isSmallerOrEqualValue(endDate)
                : startDate != null && endDate == null
                    ? isOnDay(transactions.dateCreated, startDate) |
                        transactions.dateCreated.isBiggerOrEqualValue(startDate)
                    : isOnDay(transactions.dateCreated, endDate!) |
                        isOnDay(transactions.dateCreated, startDate!) |
                        transactions.dateCreated
                            .isBetweenValues(startDate, endDate)));
  }

  Expression<bool> onlyShowMainCategoryListing($CategoriesTable tbl) {
    return tbl.mainCategoryPk.isNull();
  }

  Expression<bool> onlyShowIfCertainBudget(
      $TransactionsTable tbl, String? budgetPk) {
    return (budgetPk != null
        ? tbl.sharedReferenceBudgetPk.equals(budgetPk)
        : Constant(true));
  }

  Expression<bool> onlyShowIfNotExcludedFromBudget(
      $TransactionsTable tbl, String? budgetPk) {
    return (budgetPk != null
        ? tbl.budgetFksExclude.isNull() |
            (tbl.budgetFksExclude.isNotNull() &
                tbl.budgetFksExclude.contains(budgetPk).not())
        : Constant(true));
  }
}
