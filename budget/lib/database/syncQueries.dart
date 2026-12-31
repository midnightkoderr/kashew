part of 'tables.dart';

// Reads what changed since a given time, and writes many entries at once.
extension SyncQueries on FinanceDatabase {
  Future<List<TransactionWallet>> getAllNewWallets(DateTime lastSynced) {
    return (select(wallets)
          ..where((tbl) =>
              tbl.dateTimeModified.isBiggerOrEqualValue(lastSynced) |
              tbl.dateTimeModified.isNull()))
        .get();
  }

  Future<List<Transaction>> getAllNewTransactions(DateTime lastSynced) {
    return (select(transactions)
          ..where((tbl) =>
              tbl.dateTimeModified.isBiggerOrEqualValue(lastSynced) |
              tbl.dateTimeModified.isNull()))
        .get();
  }

  Future<List<TransactionCategory>> getAllNewCategories(DateTime lastSynced) {
    return (select(categories)
          ..where((tbl) =>
              tbl.dateTimeModified.isBiggerOrEqualValue(lastSynced) |
              tbl.dateTimeModified.isNull()))
        .get();
  }

  Future<List<CategoryBudgetLimit>> getAllNewCategoryBudgetLimits(
      DateTime lastSynced) {
    return (select(categoryBudgetLimits)
          ..where((tbl) =>
              tbl.dateTimeModified.isBiggerOrEqualValue(lastSynced) |
              tbl.dateTimeModified.isNull()))
        .get();
  }

  Future<List<TransactionAssociatedTitle>> getAllNewAssociatedTitles(
      DateTime lastSynced) {
    return (select(associatedTitles)
          ..where((tbl) =>
              tbl.dateTimeModified.isBiggerOrEqualValue(lastSynced) |
              tbl.dateTimeModified.isNull()))
        .get();
  }

  Future<List<Budget>> getAllNewBudgets(DateTime lastSynced) {
    return (select(budgets)
          ..where((tbl) =>
              tbl.dateTimeModified.isBiggerOrEqualValue(lastSynced) |
              tbl.dateTimeModified.isNull()))
        .get();
  }

  Future<List<Objective>> getAllNewObjectives(DateTime lastSynced) {
    return (select(objectives)
          ..where((tbl) =>
              tbl.dateTimeModified.isBiggerOrEqualValue(lastSynced) |
              tbl.dateTimeModified.isNull()))
        .get();
  }

  Future<List<ScannerTemplate>> getAllNewScannerTemplates(DateTime lastSynced) {
    return (select(scannerTemplates)
          ..where((tbl) =>
              tbl.dateTimeModified.isBiggerOrEqualValue(lastSynced) |
              tbl.dateTimeModified.isNull()))
        .get();
  }

  // ************************************************************
  // The following functions should only be used for data sync
  // Unless another use case makes sense
  // These are also not logged into the Delete log!
  // ************************************************************



  // This doesn't handle shared transactions!
  // updateShared is always false
  // This cannot create new entries, we need a companion for that! (use the function below!)
  // This is good for a migration!
  Future<bool> updateBatchTransactionsOnly(
      List<Transaction> transactionsInserting) async {
    await batch((batch) {
      batch.insertAll(transactions, transactionsInserting,
          mode: InsertMode.insertOrReplace);
    });
    return true;
  }

  Future<bool> createBatchTransactionsOnly(
      List<TransactionsCompanion> transactionsInserting) async {
    await batch((batch) {
      batch.insertAll(transactions, transactionsInserting,
          mode: InsertMode.insert);
    });
    return true;
  }

  Future<bool> createBatchAssociatedTitlesOnly(
      List<AssociatedTitlesCompanion> titlesInserting) async {
    await batch((batch) {
      batch.insertAll(associatedTitles, titlesInserting,
          mode: InsertMode.insert);
    });
    return true;
  }

  Future<bool> updateBatchWalletsOnly(
      List<TransactionWallet> walletsInserting) async {
    await batch((batch) {
      batch.insertAll(wallets, walletsInserting,
          mode: InsertMode.insertOrReplace);
    });
    return true;
  }

  Future<bool> updateBatchCategoriesOnly(
      List<TransactionCategory> categoriesInserting) async {
    await batch((batch) {
      batch.insertAll(categories, categoriesInserting,
          mode: InsertMode.insertOrReplace);
    });
    return true;
  }

  // This doesn't handle order of budgets!
  Future<bool> updateBatchBudgetsOnly(List<Budget> budgetsInserting) async {
    await batch((batch) {
      batch.insertAll(budgets, budgetsInserting,
          mode: InsertMode.insertOrReplace);
    });
    return true;
  }

  Future<bool> updateBatchCategoryLimitsOnly(
      List<CategoryBudgetLimit> limitsInserting) async {
    await batch((batch) {
      batch.insertAll(categoryBudgetLimits, limitsInserting,
          mode: InsertMode.insertOrReplace);
    });
    return true;
  }

  Future<bool> updateBatchObjectivesOnly(
      List<Objective> objectivesInserting) async {
    await batch((batch) {
      batch.insertAll(objectives, objectivesInserting,
          mode: InsertMode.insertOrReplace);
    });
    return true;
  }

  // Future<bool> createOrUpdateBatchScannerTemplatesOnly(
  //     List<ScannerTemplate> templatesInserting) async {
  //   await batch((batch) {
  //     batch.insertAll(scannerTemplates, templatesInserting,
  //         mode: InsertMode.insertOrReplace);
  //   });
  //   return true;
  // }

  // This doesn't handle order of titles!
  Future<bool> updateBatchAssociatedTitlesOnly(
      List<TransactionAssociatedTitle> associatedTitlesInserting) async {
    await batch((batch) {
      batch.insertAll(associatedTitles, associatedTitlesInserting,
          mode: InsertMode.insertOrReplace);
    });
    return true;
  }

  // Future<int> deleteBatchWalletsGivenPks(List<int> walletPks) async {
  //   return (delete(wallets)..where((tbl) => tbl.walletPk.isIn(walletPks))).go();
  // }

  // Future<bool> deleteBatchWallets(
  //     List<TransactionWallet> walletsDeleting) async {
  //   await batch((batch) {
  //     for (TransactionWallet wallet in walletsDeleting)
  //       batch.delete(wallets, wallet);
  //   });
  //   return true;
  // }

  // Future<int> deleteBatchCategoriesGivenPks(List<int> categoryPks) async {
  //   return (delete(categories)
  //         ..where((tbl) => tbl.categoryPk.isIn(categoryPks)))
  //       .go();
  // }

  // Future<bool> deleteBatchCategories(
  //     List<TransactionCategory> categoriesDeleting) async {
  //   await batch((batch) {
  //     for (TransactionCategory category in categoriesDeleting)
  //       batch.delete(categories, category);
  //   });
  //   return true;
  // }

  // Future<int> deleteBatchBudgetsGivenPks(List<int> budgetPks) async {
  //   return (delete(budgets)..where((tbl) => tbl.budgetPk.isIn(budgetPks))).go();
  // }

  // // This doesn't handle shared budgets!
  // Future<bool> deleteBatchBudgets(List<Budget> budgetsDeleting) async {
  //   await batch((batch) {
  //     for (Budget budget in budgetsDeleting) batch.delete(budgets, budget);
  //   });
  //   return true;
  // }

  // Future<int> deleteBatchCategoryBudgetLimitsGivenPks(
  //     List<int> categoryLimitPks) async {
  //   return (delete(categoryBudgetLimits)
  //         ..where((tbl) => tbl.categoryLimitPk.isIn(categoryLimitPks)))
  //       .go();
  // }

  // Future<bool> deleteBatchCategoryBudgetLimit(
  //     List<CategoryBudgetLimit> categoryBudgetLimitDeleting) async {
  //   await batch((batch) {
  //     for (CategoryBudgetLimit categoryBudgetLimit
  //         in categoryBudgetLimitDeleting)
  //       batch.delete(categoryBudgetLimits, categoryBudgetLimit);
  //   });
  //   return true;
  // }

  // Future<int> deleteBatchAssociatedTitlesGivenTransactionPks(
  //     List<int> associatedTitlePks) async {
  //   return (delete(associatedTitles)
  //         ..where((tbl) => tbl.associatedTitlePk.isIn(associatedTitlePks)))
  //       .go();
  // }

  // // This doesn't handle order of titles!
  // Future<bool> deleteBatchAssociatedTitles(
  //     List<TransactionAssociatedTitle> associatedTitlesDeleting) async {
  //   await batch((batch) {
  //     for (TransactionAssociatedTitle associatedTitle
  //         in associatedTitlesDeleting)
  //       batch.delete(associatedTitles, associatedTitle);
  //   });
  //   return true;
  // }

  // Future<int> deleteBatchTransactionsGivenPks(List<int> transactionPks) async {
  //   return (delete(transactions)
  //         ..where((tbl) => tbl.transactionPk.isIn(transactionPks)))
  //       .go();
  // }

  // // This doesn't handle shared transactions!
  // // updateShared is always false
  // Future<bool> deleteBatchTransactions(
  //     List<Transaction> transactionsDeleting) async {
  //   await batch((batch) {
  //     for (Transaction transaction in transactionsDeleting)
  //       batch.delete(transactions, transaction);
  //   });
  //   return true;
  // }

  // Future<int> deleteBatchScannerTemplatesGivenPks(
  //     List<int> scannerTemplatePks) async {
  //   return (delete(scannerTemplates)
  //         ..where((tbl) => tbl.scannerTemplatePk.isIn(scannerTemplatePks)))
  //       .go();
  // }

  // Future<bool> deleteBatchScannerTemplates(
  //     List<ScannerTemplate> scannerTemplatesDeleting) async {
  //   await batch((batch) {
  //     for (ScannerTemplate scannerTemplate in scannerTemplatesDeleting)
  //       batch.delete(scannerTemplates, scannerTemplate);
  //   });
  //   return true;
  // }

  // ************************************************************
  // ************************************************************
}
