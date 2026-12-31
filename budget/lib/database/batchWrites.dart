part of 'tables.dart';

// Writes many entries at once.
extension BatchWrites on FinanceDatabase {
  // ************************************************************
  // These only write the entries. They don't fix the order or change the
  // modified date, so use them for imports and upgrades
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

  // This doesn't handle order of titles!
  Future<bool> updateBatchAssociatedTitlesOnly(
      List<TransactionAssociatedTitle> associatedTitlesInserting) async {
    await batch((batch) {
      batch.insertAll(associatedTitles, associatedTitlesInserting,
          mode: InsertMode.insertOrReplace);
    });
    return true;
  }
}
