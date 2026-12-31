part of 'tables.dart';

// The spending limits of categories in a budget.
extension CategoryLimitQueries on FinanceDatabase {
  Stream<List<CategoryBudgetLimit>> watchAllCategoryLimitsInBudget(
      String budgetPk) {
    return (select(categoryBudgetLimits)
          ..where((t) => t.budgetFk.equals(budgetPk)))
        .watch();
  }

  Stream<List<CategoryWithTotal>> watchAllCategoryLimitsInBudgetWithCategory(
      String budgetPk) {
    final query = (select(categories));
    return (query.join([
      leftOuterJoin(
          categoryBudgetLimits,
          categoryBudgetLimits.categoryFk.equalsExp(categories.categoryPk) &
              categoryBudgetLimits.budgetFk.equals(budgetPk))
    ])
          ..groupBy([categories.categoryPk]))
        .map((row) {
      final TransactionCategory category = row.readTable(categories);
      CategoryBudgetLimit? categoryBudgetLimit =
          row.readTableOrNull(categoryBudgetLimits);
      return CategoryWithTotal(
        category: category,
        categoryBudgetLimit: categoryBudgetLimit,
        total: 0,
        transactionCount: -1, // This indicates that it does not have this data
      );
    }).watch();
  }

  Future<List<CategoryBudgetLimit>> getAllCategorySpendingLimits() {
    return (select(categoryBudgetLimits)).get();
  }

  Future<List<CategoryBudgetLimit>> getAllCategorySpendingLimitsInBudget(
      String budgetPk) {
    return (select(categoryBudgetLimits)
          ..where((l) => l.budgetFk.equals(budgetPk)))
        .get();
  }

  (Stream<CategoryBudgetLimit?>, Future<CategoryBudgetLimit?>) getCategoryLimit(
      String? budgetPk, String? categoryPk) {
    SimpleSelectStatement<$CategoryBudgetLimitsTable, CategoryBudgetLimit>
        query = (select(categoryBudgetLimits)
          ..where((t) =>
              evaluateIfNull(
                  t.budgetFk.equals(budgetPk ?? "0"), budgetPk, true) &
              evaluateIfNull(
                  t.categoryFk.equals(categoryPk ?? "0"), categoryPk, true)));
    return (query.watchSingleOrNull(), query.getSingleOrNull());
  }

  (Stream<CategoryBudgetLimit>, Future<CategoryBudgetLimit>)
      getCategoryBudgetLimitInstance(String categoryLimitPk) {
    final SimpleSelectStatement<$CategoryBudgetLimitsTable, CategoryBudgetLimit>
        query = (select(categoryBudgetLimits)
          ..where((t) => t.categoryLimitPk.equals(categoryLimitPk)));
    return (query.watchSingle(), query.getSingle());
  }

  (Stream<List<CategoryBudgetLimit>>, Future<List<CategoryBudgetLimit>>)
      getCategoryLimits() {
    final SimpleSelectStatement<$CategoryBudgetLimitsTable, CategoryBudgetLimit>
        query = (select(categoryBudgetLimits));
    return (query.watch(), query.get());
  }

  Future<int> createOrUpdateCategoryLimit(CategoryBudgetLimit categoryLimit,
      {bool insert = false}) async {
    double maxAmount = 999999999999;
    if (categoryLimit.amount >= maxAmount)
      categoryLimit = categoryLimit.copyWith(amount: maxAmount);
    else if (categoryLimit.amount <= -maxAmount)
      categoryLimit = categoryLimit.copyWith(amount: -maxAmount);

    categoryLimit =
        categoryLimit.copyWith(dateTimeModified: Value(DateTime.now()));

    CategoryBudgetLimitsCompanion companionToInsert =
        categoryLimit.toCompanion(true);

    if (insert) {
      // Use auto incremented ID when inserting
      companionToInsert =
          companionToInsert.copyWith(categoryLimitPk: Value.absent());
    }

    return into(categoryBudgetLimits)
        .insert((companionToInsert), mode: InsertMode.insertOrReplace);
  }

  Future<bool> toggleAbsolutePercentSpendingCategoryBudgetLimits(
    AllWallets allWallets,
    String budgetPk,
    double budgetSetAmount,
    bool absoluteToPercentage,
  ) async {
    List<CategoryBudgetLimit> limitsInserting = [];
    List<CategoryBudgetLimit> categorySpendingLimits =
        await (select(categoryBudgetLimits)
              ..where((t) => t.budgetFk.equals(budgetPk)))
            .get();
    for (CategoryBudgetLimit categorySpendingLimit in categorySpendingLimits) {
      TransactionCategory category =
          await getCategoryInstance(categorySpendingLimit.categoryFk);
      double convertedAmount;
      if (category.mainCategoryPk == null) {
        // This is a main category
        convertedAmount = categorySpendingLimit.amount;
        if (absoluteToPercentage) {
          convertedAmount = categoryBudgetLimitToPrimaryCurrency(
              allWallets, categorySpendingLimit);
          convertedAmount = convertedAmount / budgetSetAmount * 100;
        } else {
          convertedAmount = convertedAmount / 100 * budgetSetAmount;
          convertedAmount = convertedAmount *
              1 /
              amountRatioToPrimaryCurrencyGivenPk(
                  allWallets, categorySpendingLimit.walletFk);
        }
      } else {
        // This is a subcategory
        CategoryBudgetLimit? categoryLimitMain = categorySpendingLimits
            .where((e) => e.categoryFk == category.mainCategoryPk)
            .toList()
            .firstOrNull;
        double convertedAmountMain = categoryLimitMain?.amount ??
            (absoluteToPercentage ? budgetSetAmount : 100);
        convertedAmount = categorySpendingLimit.amount;
        if (absoluteToPercentage) {
          convertedAmount = categoryBudgetLimitToPrimaryCurrency(
              allWallets, categorySpendingLimit);
          convertedAmount = convertedAmount / convertedAmountMain * 100;
        } else {
          convertedAmount = (convertedAmount / 100) *
              (convertedAmountMain / 100) *
              (budgetSetAmount);
          convertedAmount = convertedAmount *
              1 /
              amountRatioToPrimaryCurrencyGivenPk(
                  allWallets, categorySpendingLimit.walletFk);
        }
      }
      limitsInserting.add(categorySpendingLimit.copyWith(
          amount: convertedAmount, dateTimeModified: Value(DateTime.now())));
      await updateBatchCategoryLimitsOnly(limitsInserting);
    }
    return true;
  }

  Future deleteCategoryBudgetLimit(String categoryLimitPk) async {
    await createDeleteLog(DeleteLogType.CategoryBudgetLimit, categoryLimitPk);
    return (delete(categoryBudgetLimits)
          ..where((t) => t.categoryLimitPk.equals(categoryLimitPk)))
        .go();
  }

  Future deleteCategoryBudgetLimitsInBudget(String budgetPk) async {
    List<CategoryBudgetLimit> limitsToDelete =
        await (select(categoryBudgetLimits)
              ..where((t) => t.budgetFk.equals(budgetPk)))
            .get();
    List<String> limitPks =
        limitsToDelete.map((limit) => limit.categoryLimitPk).toList();
    await createDeleteLogs(DeleteLogType.TransactionAssociatedTitle, limitPks);
    return (delete(categoryBudgetLimits)
          ..where((t) => t.budgetFk.equals(budgetPk)))
        .go();
  }

  Future deleteCategoryBudgetLimitsInCategory(String categoryPk) async {
    List<CategoryBudgetLimit> limitsToDelete =
        await (select(categoryBudgetLimits)
              ..where((t) => t.categoryFk.equals(categoryPk)))
            .get();
    List<String> limitPks =
        limitsToDelete.map((limit) => limit.categoryLimitPk).toList();
    await createDeleteLogs(DeleteLogType.TransactionAssociatedTitle, limitPks);
    return (delete(categoryBudgetLimits)
          ..where((t) => t.categoryFk.equals(categoryPk)))
        .go();
  }

  // If a category budget limit is not tied to an existing wallet,
  // make it the primary currency
  // This is because the total banner category limits would be incorrect
  // (Would not default to a factor of one since we loop through the wallets,
  // not the wallets that the limits exist in)
  //
  // Also delete any spending category limit that is not tied to any category
  Future<bool> fixWanderingCategoryLimitsInBudget({
    required AllWallets allWallets,
  }) async {
    List<CategoryBudgetLimit> wanderingLimits =
        await (select(categoryBudgetLimits)
              ..where((t) => t.walletFk.isNotIn(allWallets.indexedByPk.keys)))
            .get();
    for (CategoryBudgetLimit limit in wanderingLimits) {
      await createOrUpdateCategoryLimit(
          limit.copyWith(walletFk: appStateSettings["selectedWalletPk"]));
    }

    //Remove limits not belonging to a category
    List<TransactionCategory> allCategories = await select(categories).get();
    List<String> categoryKeys = allCategories.map((e) => e.categoryPk).toList();
    List<CategoryBudgetLimit> wanderingCategoryLimits =
        await (select(categoryBudgetLimits)
              ..where((t) => t.categoryFk.isNotIn(categoryKeys)))
            .get();
    for (CategoryBudgetLimit limit in wanderingCategoryLimits) {
      await deleteCategoryBudgetLimit(limit.categoryLimitPk);
    }
    if (wanderingCategoryLimits.isNotEmpty)
      print("Deleted wandering spending limits with no category");

    //Remove limits not belonging to a budget
    List<Budget> allBudgets = await select(budgets).get();
    List<String> budgetKeys = allBudgets.map((e) => e.budgetPk).toList();
    List<CategoryBudgetLimit> wanderingBudgetLimits =
        await (select(categoryBudgetLimits)
              ..where((t) => t.budgetFk.isNotIn(budgetKeys)))
            .get();
    for (CategoryBudgetLimit limit in wanderingBudgetLimits) {
      await deleteCategoryBudgetLimit(limit.categoryLimitPk);
    }
    if (wanderingBudgetLimits.isNotEmpty)
      print("Deleted wandering spending limits with no budget");

    List<String> duplicatedCategoryLimits = await customSelect(
      '''
        SELECT * FROM category_budget_limits
        WHERE category_limit_pk NOT IN (
          SELECT MAX(category_limit_pk) FROM category_budget_limits
          GROUP BY budget_fk, category_fk
        )
      ''',
      readsFrom: {categoryBudgetLimits},
    ).map((row) => row.read<String>('category_limit_pk')).get();
    for (String limitPkDuplicate in duplicatedCategoryLimits) {
      await deleteCategoryBudgetLimit(limitPkDuplicate);
    }
    if (duplicatedCategoryLimits.isNotEmpty)
      print(
          "Deleted wandering spending limits that duplicate a budget AND category id");

    return true;
  }

  Stream<double?> watchTotalOfCategoryLimitsInBudgetWithCategories({
    required AllWallets allWallets,
    required String budgetPk,
    required List<String>? categoryPks,
    required List<String>? categoryPksExclude,
    required bool isAbsoluteSpendingLimit,
  }) {
    if (isAbsoluteSpendingLimit == false) {
      final totalAmt = categoryBudgetLimits.amount.sum();
      JoinedSelectStatement<$CategoryBudgetLimitsTable, CategoryBudgetLimit>
          query;

      query = selectOnly(categoryBudgetLimits)
        ..join([
          leftOuterJoin(categories,
              categories.categoryPk.equalsExp(categoryBudgetLimits.categoryFk))
        ])
        ..addColumns([totalAmt])
        ..where(categories.mainCategoryPk.isNull() &
            categoryBudgetLimits.budgetFk.equals(budgetPk) &
            isInCategory(
                categoryBudgetLimits, categoryPks, categoryPksExclude));

      return query.map((row) => row.read(totalAmt)).watchSingleOrNull();
    } else {
      List<Stream<double?>> mergedStreams = [];
      for (TransactionWallet wallet in allWallets.list) {
        final totalAmt = categoryBudgetLimits.amount.sum();
        JoinedSelectStatement<$CategoryBudgetLimitsTable, CategoryBudgetLimit>
            query;

        query = selectOnly(categoryBudgetLimits)
          ..join([
            leftOuterJoin(
                categories,
                categories.categoryPk
                    .equalsExp(categoryBudgetLimits.categoryFk))
          ])
          ..addColumns([totalAmt])
          ..where(categoryBudgetLimits.walletFk.equals(wallet.walletPk) &
              categories.mainCategoryPk.isNull() &
              categoryBudgetLimits.budgetFk.equals(budgetPk) &
              isInCategory(
                  categoryBudgetLimits, categoryPks, categoryPksExclude));

        mergedStreams.add(query
            .map(((row) =>
                (row.read(totalAmt) ?? 0) *
                (amountRatioToPrimaryCurrency(allWallets, wallet.currency))))
            .watchSingle());
      }

      return totalDoubleStream(mergedStreams);
    }
  }

  Stream<double?> watchTotalOfCategoryLimitsInBudgetWithSubCategories(
      {required AllWallets allWallets,
      required String mainCategoryPk,
      required String budgetPk,
      required List<String>? categoryPks,
      required List<String>? categoryPksExclude,
      required bool isAbsoluteSpendingLimit}) {
    if (isAbsoluteSpendingLimit == false) {
      final totalAmt = categoryBudgetLimits.amount.sum();
      JoinedSelectStatement<$CategoryBudgetLimitsTable, CategoryBudgetLimit>
          query;

      query = selectOnly(categoryBudgetLimits)
        ..join([
          leftOuterJoin(categories,
              categories.categoryPk.equalsExp(categoryBudgetLimits.categoryFk))
        ])
        ..addColumns([totalAmt])
        ..where(categories.mainCategoryPk.equals(mainCategoryPk) &
            categoryBudgetLimits.budgetFk.equals(budgetPk) &
            isInCategory(
                categoryBudgetLimits, categoryPks, categoryPksExclude));

      return query.map((row) => row.read(totalAmt)).watchSingleOrNull();
    } else {
      List<Stream<double?>> mergedStreams = [];
      for (TransactionWallet wallet in allWallets.list) {
        final totalAmt = categoryBudgetLimits.amount.sum();
        JoinedSelectStatement<$CategoryBudgetLimitsTable, CategoryBudgetLimit>
            query;

        query = selectOnly(categoryBudgetLimits)
          ..join([
            leftOuterJoin(
                categories,
                categories.categoryPk
                    .equalsExp(categoryBudgetLimits.categoryFk))
          ])
          ..addColumns([totalAmt])
          ..where(categoryBudgetLimits.walletFk.equals(wallet.walletPk) &
              categories.mainCategoryPk.equals(mainCategoryPk) &
              categoryBudgetLimits.budgetFk.equals(budgetPk) &
              isInCategory(
                  categoryBudgetLimits, categoryPks, categoryPksExclude));

        mergedStreams.add(query
            .map(((row) =>
                (row.read(totalAmt) ?? 0) *
                (amountRatioToPrimaryCurrency(allWallets, wallet.currency))))
            .watchSingle());
      }
      return totalDoubleStream(mergedStreams);
    }
  }
}
