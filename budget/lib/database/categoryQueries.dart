part of 'tables.dart';

// Categories and subcategories, and the transactions in them.
extension CategoryQueries on FinanceDatabase {
  Stream<List<TransactionCategory>> watchAllCategories({
    String? searchFor,
    int? limit,
    int? offset,
    List<String>? mainCategoryPks,
    bool? selectedIncome,
  }) {
    return (select(categories)
          ..where((c) => ((mainCategoryPks == null
                  ? onlyShowMainCategoryListing(c)
                  : c.mainCategoryPk.isIn(mainCategoryPks)) &
              (selectedIncome == true
                  ? c.income.equals(true) & c.categoryPk.equals("0").not()
                  : selectedIncome == false
                      ? c.income.equals(false) & c.categoryPk.equals("0").not()
                      : Constant(true)) &
              (searchFor == null
                  ? Constant(true)
                  : c.name
                      .collate(Collate.noCase)
                      .like("%" + (searchFor) + "%"))))
          ..orderBy([
            (c) => OrderingTerm.asc(c.mainCategoryPk),
            (c) => OrderingTerm.asc(c.order),
          ])
          ..limit(limit ?? DEFAULT_LIMIT, offset: offset ?? DEFAULT_OFFSET))
        .watch();
  }

  Stream<List<CategoryWithDetails>> watchAllMainCategoriesWithDetails({
    String? searchFor,
  }) {
    JoinedSelectStatement<HasResultSet, dynamic> query;
    final totalCount = transactions.transactionPk.count();
    query = (select(categories)
          ..where((c) => (onlyShowMainCategoryListing(c) &
              (searchFor == null
                  ? Constant(true)
                  : c.name
                      .collate(Collate.noCase)
                      .like("%" + (searchFor) + "%"))))
          ..orderBy([
            (c) => OrderingTerm.asc(c.order),
          ]))
        .join([
      leftOuterJoin(transactions,
          transactions.categoryFk.equalsExp(categories.categoryPk)),
    ])
      ..groupBy([categories.categoryPk])
      ..addColumns([totalCount]);

    return query.watch().map((rows) => rows.map((row) {
          return CategoryWithDetails(
            category: row.readTable(categories),
            numberTransactions: row.read(totalCount),
          );
        }).toList());
  }

  Stream<Map<String, TransactionCategory>> watchAllCategoriesIndexed() {
    return (select(categories)..orderBy([(w) => OrderingTerm.asc(w.order)]))
        .watch()
        .map((categories) {
      Map<String, TransactionCategory> indexedByPk = {
        for (TransactionCategory category in categories)
          category.categoryPk: category,
      };
      return indexedByPk;
    });
  }

  Stream<Map<String, TransactionCategory>> watchAllCategoriesMapped(
      {int? limit, int? offset}) {
    return (select(categories)
          ..where((c) => onlyShowMainCategoryListing(c))
          ..limit(limit ?? DEFAULT_LIMIT, offset: offset ?? DEFAULT_OFFSET))
        .watch()
        .map((categoryList) => {
              for (TransactionCategory category in categoryList)
                category.categoryPk: category
            });
  }

  Stream<Map<String, List<TransactionCategory>>>
      watchAllSubCategoriesIndexedByMainCategoryPk() {
    return (select(categories)..orderBy([(w) => OrderingTerm.asc(w.order)]))
        .watch()
        .map((categories) {
      Map<String, List<TransactionCategory>> indexedByPk = {
        for (TransactionCategory category in categories)
          category.categoryPk: categories
              .where((c) => c.mainCategoryPk == category.categoryPk)
              .toList(),
      };
      return indexedByPk;
    });
  }

  Stream<List<TransactionCategory>> watchAllSubCategoriesOfMainCategory(
      String mainCategoryPk) {
    return (select(categories)
          ..where((c) => (c.mainCategoryPk.equals(mainCategoryPk)))
          ..orderBy([(c) => OrderingTerm.asc(c.order)]))
        .watch();
  }

  Future<List<TransactionCategory>> getAllSubCategoriesOfMainCategory(
      String mainCategoryPk) {
    return (select(categories)
          ..where((c) => (c.mainCategoryPk.equals(mainCategoryPk)))
          ..orderBy([(c) => OrderingTerm.asc(c.order)]))
        .get();
  }

  Future<List<TransactionCategory>> getAllCategories(
      {int? limit,
      int? offset,
      List<String>? categoryFks,
      bool? allCategories,
      bool includeSubCategories = false}) {
    return (select(categories)
          ..where((c) => ((includeSubCategories == false
                  ? onlyShowMainCategoryListing(c)
                  : Constant(true)) &
              (allCategories != false
                  ? Constant(true)
                  : c.categoryPk.isIn(categoryFks ?? []))))
          ..orderBy([(c) => OrderingTerm.asc(c.order)])
          ..limit(limit ?? DEFAULT_LIMIT, offset: offset ?? DEFAULT_OFFSET))
        .get();
  }

  Future<Map<String, TransactionCategory>> getAllCategoriesIndexed() async {
    List<TransactionCategory> allCategories = (await ((select(categories)
          ..orderBy([(w) => OrderingTerm.asc(w.order)]))
        .get()));
    Map<String, TransactionCategory> indexedByPk = {
      for (TransactionCategory category in allCategories)
        category.categoryPk: category,
    };
    return indexedByPk;
  }

  Future<List<String>> getAllCategoryPks(
      {int? limit,
      int? offset,
      List<String>? categoryFks,
      bool? allCategories}) {
    return (select(categories)
          ..where((c) => onlyShowMainCategoryListing(categories))
          ..orderBy([(c) => OrderingTerm.asc(c.order)])
          ..limit(limit ?? DEFAULT_LIMIT, offset: offset ?? DEFAULT_OFFSET))
        .get()
        .then(
            (result) => result.map((category) => category.categoryPk).toList());
  }

  Stream<TransactionCategory> watchCategory(String categoryPk) {
    return (select(categories)..where((t) => t.categoryPk.equals(categoryPk)))
        .watchSingle();
  }

  Stream<TransactionCategory?> watchBalanceCorrectionCategory() {
    return (select(categories)..where((t) => t.categoryPk.equals("0")))
        .watchSingleOrNull();
  }

  (Stream<TransactionCategory>, Future<TransactionCategory>) getCategory(
      String categoryPk) {
    final SimpleSelectStatement<$CategoriesTable, TransactionCategory> query =
        (select(categories)..where((c) => c.categoryPk.equals(categoryPk)));
    return (query.watchSingle(), query.getSingle());
  }

  Future<TransactionCategory> getCategoryFromRowId(int rowId) {
    return (select(categories)..where((c) => c.rowId.equals(rowId)))
        .getSingle();
  }

  // get category given key
  Future<TransactionCategory> getCategoryInstance(String categoryPk) {
    return (select(categories)..where((c) => c.categoryPk.equals(categoryPk)))
        .getSingle();
  }

  Future<TransactionCategory?> getCategoryInstanceOrNull(String categoryPk) {
    return (select(categories)..where((c) => c.categoryPk.equals(categoryPk)))
        .getSingleOrNull();
  }

  // get category given name
  // Returns either subcategory or category!
  Future<TransactionCategory> getCategoryInstanceGivenName(String name) async {
    return (await (select(categories)..where((c) => c.name.equals(name))).get())
        .first;
  }

  // Returns either subcategory or category!
  Future<TransactionCategory> getCategoryInstanceGivenNameTrim(
      String name) async {
    return (await (select(categories)
              ..where((c) =>
                  c.name.lower().trim().equals(name.toLowerCase().trim())))
            .get())
        .first;
  }

  Future<int> getAmountOfCategories() async {
    return (await (select(categories)
              ..where((c) => onlyShowMainCategoryListing(c)))
            .get())
        .length;
  }

  Future<int> getAmountOfSubCategories(String mainCategoryPk) async {
    return (await (select(categories)
              ..where((c) => c.mainCategoryPk.equals(mainCategoryPk)))
            .get())
        .length;
  }

  Future<List<int?>> getTotalCountOfCategories() async {
    final totalCount = categories.categoryPk.count();
    final query = selectOnly(categories)..addColumns([totalCount]);
    return query.map((row) => row.read(totalCount)).get();
  }

  // create or update a category
  Future<int> createOrUpdateCategory(
    TransactionCategory category, {
    DateTime? customDateTimeModified,
    bool insert = false,
  }) async {
    category = category.copyWith(name: category.name.trim());
    category = category.copyWith(
        dateTimeModified: Value(customDateTimeModified ?? DateTime.now()));
    CategoriesCompanion companionToInsert = category.toCompanion(true);

    if (insert) {
      // Use auto incremented ID when inserting
      companionToInsert =
          companionToInsert.copyWith(categoryPk: Value.absent());
    }

    // We need to ensure the value is set back to null, so insert/replace
    int result = await into(categories)
        .insert((companionToInsert), mode: InsertMode.insertOrReplace);

    return result;
  }

  Future moveCategory(String categoryPk, int newPosition, int oldPosition,
      {String? mainCategoryPk}) async {
    List<TransactionCategory> categoriesList = await (select(categories)
          ..where((c) => mainCategoryPk == null
              ? onlyShowMainCategoryListing(c)
              : c.mainCategoryPk.equals(mainCategoryPk))
          ..orderBy([(c) => OrderingTerm.asc(c.order)]))
        .get();
    await batch((batch) {
      if (newPosition > oldPosition) {
        for (TransactionCategory category in categoriesList) {
          batch.update(
            categories,
            CategoriesCompanion(
              order: Value(category.order - 1),
              dateTimeModified: Value(DateTime.now()),
            ),
            where: (c) =>
                c.categoryPk.equals(category.categoryPk) &
                c.order.isBiggerOrEqualValue(oldPosition) &
                c.order.isSmallerOrEqualValue(newPosition),
          );
        }
      } else {
        for (TransactionCategory category in categoriesList) {
          batch.update(
            categories,
            CategoriesCompanion(
              order: Value(category.order + 1),
              dateTimeModified: Value(DateTime.now()),
            ),
            where: (c) =>
                c.categoryPk.equals(category.categoryPk) &
                c.order.isBiggerOrEqualValue(newPosition) &
                c.order.isSmallerOrEqualValue(oldPosition),
          );
        }
      }
      batch.update(
        categories,
        CategoriesCompanion(
          order: Value(newPosition),
          dateTimeModified: Value(DateTime.now()),
        ),
        where: (c) => c.categoryPk.equals(categoryPk),
      );
    });
  }

  Future<bool> shiftCategories(int direction, int pastIndexIncluding,
      {String? mainCategoryPk}) async {
    List<TransactionCategory> categoryList = await (select(categories)
          ..where((c) => mainCategoryPk == null
              ? onlyShowMainCategoryListing(c)
              : c.mainCategoryPk.equals(mainCategoryPk))
          ..orderBy([(c) => OrderingTerm.asc(c.order)]))
        .get();
    if (direction == -1 || direction == 1) {
      for (TransactionCategory category in categoryList) {
        await (update(categories)
              ..where(
                (c) =>
                    c.order.isBiggerOrEqualValue(pastIndexIncluding) &
                    c.categoryPk.equals(category.categoryPk),
              ))
            .write(
          CategoriesCompanion(
            order: Value(category.order + direction),
            dateTimeModified: Value(DateTime.now()),
          ),
        );
      }
    } else {
      return false;
    }
    return true;
  }

  Future<bool> fixOrderCategories(
      {String? mainCategoryPkIfSubCategoryOrderFixing}) async {
    List<TransactionCategory> categoriesList = await (select(categories)
          ..where((c) => mainCategoryPkIfSubCategoryOrderFixing == null
              ? onlyShowMainCategoryListing(c)
              : c.mainCategoryPk.equals(mainCategoryPkIfSubCategoryOrderFixing))
          ..orderBy([(t) => OrderingTerm.asc(t.order)]))
        .get();
    bool requiresUpdate = false;
    for (int i = 0; i < categoriesList.length; i++) {
      if (categoriesList[i].order != i && requiresUpdate == false)
        requiresUpdate = true;
      categoriesList[i] = categoriesList[i].copyWith(
        order: i,
        // Don't update the dateTimeModified, opening the page will cause them all to have a new dateTimeModified... when something was actually not modified
        // dateTimeModified: Value(DateTime.now()),
      );
    }
    if (requiresUpdate) {
      print("Fixing order for categories");
      await batch((batch) {
        batch.insertAll(categories, categoriesList, mode: InsertMode.replace);
      });
    }
    return true;
  }

  Future<List<Transaction>> getAllTransactionsFromCategory(String categoryPk) {
    return (select(transactions)
          ..where((tbl) {
            return tbl.categoryFk.equals(categoryPk);
          })
          ..orderBy([(t) => OrderingTerm.desc(t.dateCreated)]))
        .get();
  }

  Future<List<Transaction>> getAllTransactionsFromSubCategory(
      String categoryPk) {
    return (select(transactions)
          ..where((tbl) {
            return tbl.subCategoryFk.equals(categoryPk);
          })
          ..orderBy([(t) => OrderingTerm.desc(t.dateCreated)]))
        .get();
  }

  Future<List<Transaction>> getAllTransactionsSharedInCategory(categoryFk) {
    return (select(transactions)
          ..where((tbl) {
            return tbl.sharedKey.isNotNull() &
                tbl.categoryFk.equals(categoryFk);
          }))
        .get();
  }

  Stream<List<int?>> watchTotalCountOfTransactionsInCategory(
      String categoryPk) {
    final totalCount = transactions.transactionPk.count();
    final query = selectOnly(transactions)
      ..addColumns([totalCount])
      ..where(transactions.categoryFk.equals(categoryPk));
    return query.map((row) => row.read(totalCount)).watch();
  }

  Stream<List<int?>> watchTotalCountOfTransactionsInSubCategory(
      String categoryPk) {
    final totalCount = transactions.transactionPk.count();
    final query = selectOnly(transactions)
      ..addColumns([totalCount])
      ..where(transactions.subCategoryFk.equals(categoryPk));
    return query.map((row) => row.read(totalCount)).watch();
  }

  Future moveTransactionsToCategory(List<Transaction> transactionsToMove,
      String categoryPk, String? subCategoryPk, bool clearSubcategory) async {
    List<Transaction> allTransactionsToUpdate = [];
    if (clearSubcategory == false && subCategoryPk == null) {
      List<String> subCategories =
          (await database.getAllSubCategoriesOfMainCategory(categoryPk))
              .map((c) => c.categoryPk)
              .toList();
      for (Transaction transaction in transactionsToMove) {
        bool clearSubCategory = true;
        if (subCategories.contains(transaction.subCategoryFk)) {
          clearSubCategory = false;
        }
        allTransactionsToUpdate.add(transaction.copyWith(
          categoryFk: categoryPk,
          dateTimeModified: Value(DateTime.now()),
          subCategoryFk: Value(
              clearSubCategory == true ? null : transaction.subCategoryFk),
        ));
      }
    } else {
      for (Transaction transaction in transactionsToMove) {
        allTransactionsToUpdate.add(transaction.copyWith(
          categoryFk: categoryPk,
          dateTimeModified: Value(DateTime.now()),
          subCategoryFk: Value(subCategoryPk),
        ));
      }
    }

    return await updateBatchTransactionsOnly(allTransactionsToUpdate);
  }

  Future unAssignSubCategoryFromTransactions(String categoryPk) async {
    List<Transaction> transactionsWithSubCategory =
        await getAllTransactionsFromSubCategory(categoryPk);
    List<Transaction> transactionsInserting = [];
    for (Transaction transaction in transactionsWithSubCategory) {
      transactionsInserting.add(transaction.copyWith(
          subCategoryFk: Value(null), dateTimeModified: Value(DateTime.now())));
    }
    await updateBatchTransactionsOnly(transactionsInserting);
  }

  //delete category given key
  Future deleteCategory(String categoryPk, int order) async {
    await deleteCategoryTitles(categoryPk);
    await deleteCategoryTransactions(categoryPk);
    await unAssignSubCategoryFromTransactions(categoryPk);
    await deleteCategoryBudgetLimitsInCategory(categoryPk);
    // List<Transaction> sharedTransactionsInCategory =
    //     await getAllTransactionsSharedInCategory(categoryPk);
    // print(sharedTransactionsInCategory);
    // await Future.wait([
    //   for (Transaction transaction in sharedTransactionsInCategory)
    //     // delete shared transactions one by one, need to update the server
    //     deleteTransaction(transaction.transactionPk)
    // ]);
    TransactionCategory category = await getCategoryInstance(categoryPk);
    if (category.mainCategoryPk != null) {
      // a subcategory
      await shiftCategories(-1, order, mainCategoryPk: category.mainCategoryPk);
    } else {
      await shiftCategories(-1, order);
    }
    // print("DELETING");
    // print(categoryPk);
    await createDeleteLog(DeleteLogType.TransactionCategory, categoryPk);
    // Delete any category with same key, or subcategory with that key
    return (delete(categories)
          ..where((c) =>
              c.categoryPk.equals(categoryPk) |
              c.mainCategoryPk.equals(categoryPk)))
        .go();
  }

  //delete transactions that belong to specific category key
  Future deleteCategoryTransactions(String categoryPk) async {
    List<Transaction> transactionsToDelete = await (select(transactions)
          ..where((t) => t.categoryFk.equals(categoryPk)))
        .get();
    List<String> transactionPks = transactionsToDelete
        .map((transaction) => transaction.transactionPk)
        .toList();
    await createDeleteLogs(DeleteLogType.Transaction, transactionPks);
    return (delete(transactions)..where((t) => t.categoryFk.equals(categoryPk)))
        .go();
  }

  Future mergeAndDeleteCategory(
      TransactionCategory categoryFrom, TransactionCategory categoryTo) async {
    List<Transaction> transactionsToUpdate =
        await getAllTransactionsFromCategory(categoryFrom.categoryPk);
    // This is good for shared budgets, but shared is discontinued
    // for (Transaction transaction in transactionsToUpdate) {
    //   Transaction transactionEdited =
    //       transaction.copyWith(categoryFk: categoryTo.categoryPk);
    //   await database.createOrUpdateTransaction(transactionEdited);
    // }
    List<Transaction> transactionsEdited = [];
    for (Transaction transaction in transactionsToUpdate) {
      transactionsEdited.add(transaction.copyWith(
          categoryFk: categoryTo.categoryPk,
          subCategoryFk: Value(transaction.subCategoryFk),
          dateTimeModified: Value(DateTime.now())));
    }
    await updateBatchTransactionsOnly(transactionsEdited);

    List<TransactionAssociatedTitle> associatedTitlesToUpdate =
        await getAllAssociatedTitlesInCategory(categoryFrom.categoryPk);
    List<TransactionAssociatedTitle> associatedTitlesEdited = [];
    for (TransactionAssociatedTitle title in associatedTitlesToUpdate) {
      associatedTitlesEdited.add(title.copyWith(
          categoryFk: categoryTo.categoryPk,
          dateTimeModified: Value(DateTime.now())));
    }
    await updateBatchAssociatedTitlesOnly(associatedTitlesEdited);

    // Move all subcategories into the new category
    List<TransactionCategory> allSubCategories = await database
        .getAllSubCategoriesOfMainCategory(categoryFrom.categoryPk);
    List<TransactionCategory> categoriesEdited = [];
    int order =
        await database.getAmountOfSubCategories(categoryFrom.categoryPk);
    for (TransactionCategory category in allSubCategories) {
      categoriesEdited.add(
        category.copyWith(
          mainCategoryPk: Value(categoryTo.categoryPk),
          dateTimeModified: Value(DateTime.now()),
          order: order,
        ),
      );
      order = order + 1;
    }
    await updateBatchCategoriesOnly(categoriesEdited);

    // Delete the old category
    await database.deleteCategory(categoryFrom.categoryPk, categoryFrom.order);
  }

  Future mergeAndDeleteSubCategory(TransactionCategory subCategoryFrom,
      TransactionCategory subCategoryTo) async {
    List<Transaction> transactionsToUpdate =
        await getAllTransactionsFromSubCategory(subCategoryFrom.categoryPk);

    List<Transaction> transactionsEdited = [];
    for (Transaction transaction in transactionsToUpdate) {
      transactionsEdited.add(transaction.copyWith(
          subCategoryFk: Value(subCategoryTo.categoryPk),
          dateTimeModified: Value(DateTime.now())));
    }
    await updateBatchTransactionsOnly(transactionsEdited);

    // Delete the old subcategory
    await database.deleteCategory(
      subCategoryFrom.categoryPk,
      subCategoryFrom.order,
    );
  }

  Future makeMainCategoryIntoSubcategory(
      TransactionCategory categoryFrom, TransactionCategory categoryTo) async {
    List<Transaction> transactionsToUpdate =
        await getAllTransactionsFromCategory(categoryFrom.categoryPk);
    List<Transaction> transactionsEdited = [];
    for (Transaction transaction in transactionsToUpdate) {
      transactionsEdited.add(transaction.copyWith(
          categoryFk: categoryTo.categoryPk,
          subCategoryFk: Value(categoryFrom.categoryPk),
          dateTimeModified: Value(DateTime.now())));
    }
    await updateBatchTransactionsOnly(transactionsEdited);

    await shiftCategories(-1, categoryFrom.order);

    await database.createOrUpdateCategory(
      categoryFrom.copyWith(
        mainCategoryPk: Value(categoryTo.categoryPk),
        order: await database.getAmountOfSubCategories(categoryTo.categoryPk),
      ),
    );
  }

  Future makeSubcategoryIntoMainCategory(
      TransactionCategory categoryFrom) async {
    List<Transaction> transactionsToUpdate =
        await getAllTransactionsFromSubCategory(categoryFrom.categoryPk);
    List<Transaction> transactionsEdited = [];
    for (Transaction transaction in transactionsToUpdate) {
      transactionsEdited.add(
        transaction.copyWith(
          categoryFk: categoryFrom.categoryPk,
          subCategoryFk: Value(null),
          dateTimeModified: Value(DateTime.now()),
        ),
      );
    }
    await updateBatchTransactionsOnly(transactionsEdited);

    await shiftCategories(-1, categoryFrom.order,
        mainCategoryPk: categoryFrom.mainCategoryPk);

    await database.createOrUpdateCategory(
      categoryFrom.copyWith(
        mainCategoryPk: Value(null),
        order: await database.getAmountOfCategories(),
      ),
    );
  }
}
