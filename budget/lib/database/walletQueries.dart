part of 'tables.dart';

// Accounts, their balances, and moving transactions between them.
extension WalletQueries on FinanceDatabase {
  Stream<List<TransactionWallet>> watchAllWallets(
      {String? searchFor, int? limit, int? offset}) {
    return (select(wallets)
          ..where((w) => (searchFor == null
              ? Constant(true)
              : w.name.collate(Collate.noCase).like("%" + (searchFor) + "%")))
          ..orderBy([(w) => OrderingTerm.asc(w.order)])
          ..limit(limit ?? DEFAULT_LIMIT, offset: offset ?? DEFAULT_OFFSET))
        .watch();
  }

  Stream<AllWallets> watchAllWalletsIndexed() {
    return (select(wallets)..orderBy([(w) => OrderingTerm.asc(w.order)]))
        .watch()
        .map((wallets) {
      Map<String, TransactionWallet> indexedByPk = {
        for (TransactionWallet wallet in wallets) wallet.walletPk: wallet,
      };
      return AllWallets(
        list: wallets,
        indexedByPk: indexedByPk,
      );
    });
  }

  Stream<List<WalletWithDetails>> watchAllWalletsWithDetails(
      {String? searchFor,
      HomePageWidgetDisplay? homePageWidgetDisplay,
      bool mergeLikeCurrencies = false}) {
    JoinedSelectStatement<HasResultSet, dynamic> query;
    final totalCount = transactions.transactionPk.count();
    final totalSpent =
        transactions.amount.sum(filter: transactions.paid.equals(true));
    query = (select(wallets)
          ..where((w) => ((homePageWidgetDisplay != null
                  ? w.homePageWidgetDisplay
                      .contains(homePageWidgetDisplay.index.toString())
                  : Constant(true)) &
              (searchFor == null
                  ? Constant(true)
                  : w.name
                      .collate(Collate.noCase)
                      .like("%" + (searchFor) + "%"))))
          ..orderBy([(w) => OrderingTerm.asc(w.order)]))
        .join([
      leftOuterJoin(
          transactions, transactions.walletFk.equalsExp(wallets.walletPk)),
    ])
      // ..where(transactions.walletFk.isNull() |
      //     onlyShowIfFollowCustomPeriodCycle(
      //         transactions, homePageWidgetDisplay != null,
      //         cycleSettingsExtension: homePageWidgetDisplay ==
      //                 HomePageWidgetDisplay.WalletSwitcher
      //             ? "Wallets"
      //             : homePageWidgetDisplay == HomePageWidgetDisplay.WalletList
      //                 ? "WalletsList"
      //                 : ""))
      ..groupBy(mergeLikeCurrencies ? [wallets.currency] : [wallets.walletPk])
      ..addColumns([totalCount, totalSpent]);

    return query.watch().map((rows) => rows.map((row) {
          return WalletWithDetails(
            wallet: row.readTable(wallets),
            numberTransactions: row.read(totalCount),
            totalSpent: row.read(totalSpent),
          );
        }).toList());
  }

  Future<List<TransactionWallet>> getAllWallets({int? limit, int? offset}) {
    return (select(wallets)
          ..orderBy([(w) => OrderingTerm.asc(w.order)])
          ..limit(limit ?? DEFAULT_LIMIT, offset: offset ?? DEFAULT_OFFSET))
        .get();
  }

  (Stream<List<TransactionWallet>>, Future<List<TransactionWallet>>)
      getAllPinnedWallets(HomePageWidgetDisplay homePageWidgetDisplay) {
    final query = (select(wallets)
      ..where((tbl) => tbl.homePageWidgetDisplay
          .contains(homePageWidgetDisplay.index.toString()))
      ..orderBy([(b) => OrderingTerm.asc(b.order)]));
    return (query.watch(), query.get());
  }

  Future<List<String?>> getUniqueCurrenciesFromWallets() {
    final query = selectOnly(wallets, distinct: true)
      ..addColumns([wallets.currency])
      ..where(wallets.currency.isNotNull());

    return query.map((row) => row.read(wallets.currency)).get();
  }

  Stream<TransactionWallet> getWallet(String walletPk) {
    return (select(wallets)..where((w) => w.walletPk.equals(walletPk)))
        .watchSingle();
  }

  // get wallet given id
  Future<TransactionWallet> getWalletInstance(String walletPk) {
    return (select(wallets)..where((w) => w.walletPk.equals(walletPk)))
        .getSingle();
  }

  Future<TransactionWallet?> getWalletInstanceOrNull(String walletPk) {
    return (select(wallets)..where((w) => w.walletPk.equals(walletPk)))
        .getSingleOrNull();
  }

  // get wallet given name
  Future<TransactionWallet> getWalletInstanceGivenName(String name) async {
    return (await (select(wallets)..where((w) => w.name.equals(name))).get())
        .first;
  }

  // get wallet given name, to lower and trim
  Future<TransactionWallet> getWalletInstanceGivenNameTrim(String name) async {
    return (await (select(wallets)
              ..where((w) =>
                  w.name.lower().trim().equals(name.toLowerCase().trim())))
            .get())
        .first;
  }

  Future<TransactionWallet> getWalletFromRowId(int rowId) {
    return (select(wallets)..where((w) => w.rowId.equals(rowId))).getSingle();
  }

  Future<TransactionWallet?> getRelatingWallet(String searchFor) async {
    Future<TransactionWallet?> getCategory(
            Expression<bool> nameMatching) async =>
        (await (select(wallets)
                  ..where((w) => nameMatching)
                  ..limit(1)
                  ..orderBy([(w) => OrderingTerm.desc(w.order)]))
                .get())
            .firstOrNull;

    TransactionWallet? wallet;
    wallet = await getCategory(wallets.name.equals(searchFor));
    if (wallet == null)
      wallet = await getCategory(
          wallets.name.lower().trim().equals(searchFor.toLowerCase().trim()));
    if (wallet == null)
      wallet = await getCategory(
          wallets.name.collate(Collate.noCase).like("%" + searchFor + "%"));
    return wallet;
  }

  Future getAmountOfWallets() async {
    return (await select(budgets).get()).length;
  }

  Future<List<int?>> getTotalCountOfWallets() async {
    final totalCount = wallets.walletPk.count();
    final query = selectOnly(wallets)..addColumns([totalCount]);
    return query.map((row) => row.read(totalCount)).get();
  }

  //create or update a new wallet
  Future<int> createOrUpdateWallet(TransactionWallet wallet,
      {DateTime? customDateTimeModified, bool insert = false}) {
    wallet = wallet.copyWith(name: wallet.name.trim());
    wallet = wallet.copyWith(
        dateTimeModified: Value(customDateTimeModified ?? DateTime.now()));
    WalletsCompanion companionToInsert = wallet.toCompanion(true);

    if (insert) {
      // Use auto incremented ID when inserting
      companionToInsert = companionToInsert.copyWith(
        walletPk: Value.absent(),
        homePageWidgetDisplay: Value(defaultWalletHomePageWidgetDisplay),
      );
    }

    return into(wallets)
        .insert((companionToInsert), mode: InsertMode.insertOrReplace);
  }

  Future moveWallet(String walletPk, int newPosition, int oldPosition) async {
    List<TransactionWallet> walletsList = await (select(wallets)
          ..orderBy([(w) => OrderingTerm.asc(w.order)]))
        .get();
    await batch((batch) {
      if (newPosition > oldPosition) {
        for (TransactionWallet wallet in walletsList) {
          batch.update(
            wallets,
            WalletsCompanion(
              order: Value(wallet.order - 1),
              dateTimeModified: Value(DateTime.now()),
            ),
            where: (w) =>
                w.walletPk.equals(wallet.walletPk) &
                w.order.isBiggerOrEqualValue(oldPosition) &
                w.order.isSmallerOrEqualValue(newPosition),
          );
        }
      } else {
        for (TransactionWallet wallet in walletsList) {
          batch.update(
            wallets,
            WalletsCompanion(
              order: Value(wallet.order + 1),
              dateTimeModified: Value(DateTime.now()),
            ),
            where: (w) =>
                w.walletPk.equals(wallet.walletPk) &
                w.order.isBiggerOrEqualValue(newPosition) &
                w.order.isSmallerOrEqualValue(oldPosition),
          );
        }
      }
      batch.update(
        wallets,
        WalletsCompanion(
          order: Value(newPosition),
          dateTimeModified: Value(DateTime.now()),
        ),
        where: (w) => w.walletPk.equals(walletPk),
      );
    });
  }

  Future<bool> shiftWallets(int direction, int pastIndexIncluding) async {
    List<TransactionWallet> walletsList = await (select(wallets)
          ..orderBy([(b) => OrderingTerm.asc(b.order)]))
        .get();
    if (direction == -1 || direction == 1) {
      for (TransactionWallet wallet in walletsList) {
        await (update(wallets)
              ..where(
                (w) =>
                    w.order.isBiggerOrEqualValue(pastIndexIncluding) &
                    w.walletPk.equals(wallet.walletPk),
              ))
            .write(
          WalletsCompanion(
            order: Value(wallet.order + direction),
            dateTimeModified: Value(DateTime.now()),
          ),
        );
      }
    } else {
      return false;
    }
    return true;
  }

  Future<bool> fixOrderWallets() async {
    List<TransactionWallet> walletsList = await (select(wallets)
          ..orderBy([(t) => OrderingTerm.asc(t.order)]))
        .get();
    bool requiresUpdate = false;
    for (int i = 0; i < walletsList.length; i++) {
      if (walletsList[i].order != i && requiresUpdate == false)
        requiresUpdate = true;
      walletsList[i] = walletsList[i].copyWith(
        order: i,
        // Don't update the dateTimeModified, opening the page will cause them all to have a new dateTimeModified... when something was actually not modified
        // dateTimeModified: Value(DateTime.now()),
      );
    }
    if (requiresUpdate) {
      print("Fixing order for wallets");
      await batch((batch) {
        batch.insertAll(wallets, walletsList, mode: InsertMode.replace);
      });
    }
    return true;
  }

  // Delete an account and its transactions.
  // mergedIntoPk: its transactions were moved to this account
  // isMoved: the account lives on under the pk "0", so it keeps its star
  Future deleteWallet(String walletPk, int order,
      {bool isMoved = false, String? mergedIntoPk}) async {
    TransactionWallet? newPrimaryCandidate;

    if (walletPk == "0") {
      newPrimaryCandidate = (await (select(wallets)
                ..where((w) => w.walletPk.isNotValue("0"))
                ..orderBy([(w) => OrderingTerm.asc(w.order)]))
              .get())
          .firstOrNull;
      if (newPrimaryCandidate == null)
        throw "Can't find another wallet to make default";
    }

    if (appStateSettings["selectedWalletPk"] == walletPk) {
      // Don't silently star another account when the starred one is deleted
      if (isMoved == false) await removeDefaultWallet();
      setPrimaryWallet("0");
    }

    final TransactionWallet? newPrimary = newPrimaryCandidate;
    // All or nothing, so an interruption can't leave half an account behind
    await transaction(() async {
      if (isMoved) {
        await _replaceWalletReferences(walletPk, "0", mergedIntoPk: "0");
      } else if (newPrimary != null) {
        // This account gets the pk "0" below, in convertToPrimaryWallet
        await _replaceWalletReferences("0", "0",
            newCurrencyOfPk: newPrimary.walletPk);
      } else {
        await _replaceWalletReferences(walletPk, mergedIntoPk ?? "0",
            mergedIntoPk: mergedIntoPk);
      }

      await deleteWalletsTransactions(walletPk);
      await shiftWallets(-1, order);
      await createDeleteLog(DeleteLogType.TransactionWallet, walletPk);
      await (delete(wallets)..where((w) => w.walletPk.equals(walletPk))).go();

      if (newPrimary != null) {
        await convertToPrimaryWallet(newPrimary);
      }
    });
  }

  // Goals, budgets and category limits have an amount in the currency of an
  // account. Before `walletPk` is removed, convert these to the currency of
  // `newWalletPk` and point them there.
  // mergedIntoPk: the account that replaces it in budget filters and
  // notification templates. When null it is taken out of them.
  // newCurrencyOfPk: the account with the new currency, if not `newWalletPk`
  Future<void> _replaceWalletReferences(String walletPk, String newWalletPk,
      {String? mergedIntoPk, String? newCurrencyOfPk}) async {
    String? currency = (await getWalletInstanceOrNull(walletPk))?.currency;
    String? newCurrency =
        (await getWalletInstanceOrNull(newCurrencyOfPk ?? newWalletPk))
            ?.currency;
    double ratio =
        currency == null || newCurrency == null || currency == newCurrency
            ? 1
            : (amountRatioFromToCurrency(currency, newCurrency) ?? 1);

    for (Objective objective in await (select(objectives)
          ..where((o) => o.walletFk.equals(walletPk)))
        .get()) {
      await update(objectives).replace(objective.copyWith(
        walletFk: newWalletPk,
        // -1 marks a loan without a total, it is not an amount
        amount: objective.amount == -1 ? -1 : objective.amount * ratio,
        dateTimeModified: Value(DateTime.now()),
      ));
    }

    for (CategoryBudgetLimit limit in await (select(categoryBudgetLimits)
          ..where((l) => l.walletFk.equals(walletPk)))
        .get()) {
      await update(categoryBudgetLimits).replace(limit.copyWith(
        walletFk: newWalletPk,
        amount: limit.amount * ratio,
        dateTimeModified: Value(DateTime.now()),
      ));
    }

    for (Budget budget in await select(budgets).get()) {
      List<String>? walletFks = budget.walletFks;
      if (walletFks != null && walletFks.contains(walletPk)) {
        List<String> newWalletFks = {
          for (String pk in walletFks)
            if (pk != walletPk) pk else if (mergedIntoPk != null) mergedIntoPk
        }.toList();
        // An empty filter would mean all accounts, so a budget for only this
        // account keeps it and stays empty
        if (newWalletFks.isNotEmpty) walletFks = newWalletFks;
      }
      bool hasAmountInWallet = budget.walletFk == walletPk;
      if (hasAmountInWallet == false && walletFks == budget.walletFks) continue;
      await update(budgets).replace(budget.copyWith(
        walletFk: hasAmountInWallet ? newWalletPk : budget.walletFk,
        amount: hasAmountInWallet ? budget.amount * ratio : budget.amount,
        walletFks: Value(walletFks),
        dateTimeModified: Value(DateTime.now()),
      ));
    }

    // "-1" asks for the account
    await (update(scannerTemplates)..where((t) => t.walletFk.equals(walletPk)))
        .write(ScannerTemplatesCompanion(
            walletFk: Value(mergedIntoPk ?? "-1"),
            dateTimeModified: Value(DateTime.now())));
  }

  Future convertToPrimaryWallet(TransactionWallet sourceWallet) async {
    // If the source if the main wallet (we cannot delete it)
    // Move transactions the other way and update parameters if moving to main wallet

    // The old "0" account is replaced, so its star doesn't carry over
    if (appStateSettings["selectedWalletPk"] == "0") {
      await removeDefaultWallet();
    }

    await transaction(() async {
      // Still there when it was merged into the source, and not deleted
      if (await getWalletInstanceOrNull("0") != null) {
        await _replaceWalletReferences("0", "0",
            mergedIntoPk: "0", newCurrencyOfPk: sourceWallet.walletPk);
      }
      // Update the primary wallet to match old, create an entirely new wallet copy under "0"
      await createOrUpdateWallet(sourceWallet.copyWith(walletPk: "0")); // "0"
      // Force move transactions over from old to new "0"
      await transferTransactionsOnly(sourceWallet.walletPk, "0");
      // Delete the duplicate, the old
      await deleteWallet(sourceWallet.walletPk, sourceWallet.order,
          isMoved: true);
      await fixOrderWallets();
    });
  }

  //delete transactions that belong to specific wallet key
  Future deleteWalletsTransactions(String walletPk) async {
    List<Transaction> transactionPkForDelete = await (select(transactions)
          ..where((tbl) {
            return tbl.walletFk.equals(walletPk);
          }))
        .get();
    List<String> transactionPks =
        transactionPkForDelete.map((t) => t.transactionPk).toList();
    await createDeleteLogs(DeleteLogType.Transaction, transactionPks);
    return (delete(transactions)..where((t) => t.walletFk.equals(walletPk)))
        .go();
  }

  Future<List<Transaction>> getAllTransactionsFromWallet(String walletPk) {
    return (select(transactions)
          ..where((tbl) {
            return tbl.walletFk.equals(walletPk) & tbl.paid.equals(true);
          })
          ..orderBy([(t) => OrderingTerm.desc(t.dateCreated)]))
        .get();
  }

  Future<bool> moveWalletTransactions(
    AllWallets allWallets,
    String? walletPk,
    String toWalletPk, {
    List<Transaction>? transactionsToMove,
  }) async {
    List<Transaction> transactionsForMove = transactionsToMove ??
        (await (select(transactions)
              ..where((tbl) {
                return tbl.walletFk.equals(walletPk!);
              }))
            .get());
    List<Transaction> allTransactionsToUpdate = [];
    for (Transaction transaction in transactionsForMove) {
      allTransactionsToUpdate.add(transaction.copyWith(
        amount: (amountRatioFromToCurrency(
                    allWallets.indexedByPk[transaction.walletFk]?.currency ??
                        "usd",
                    allWallets.indexedByPk[toWalletPk]?.currency ?? "usd") ??
                1) *
            transaction.amount,
        dateTimeModified: Value(DateTime.now()),
        walletFk: toWalletPk,
      ));
    }
    await updateBatchTransactionsOnly(allTransactionsToUpdate);
    return true;
  }

  Future<bool> transferTransactionsOnly(
      String walletPk, String toWalletPk) async {
    List<Transaction> transactionsForMove = (await (select(transactions)
          ..where((tbl) {
            return tbl.walletFk.equals(walletPk);
          }))
        .get());
    List<Transaction> allTransactionsToUpdate = [];
    for (Transaction transaction in transactionsForMove) {
      allTransactionsToUpdate.add(transaction.copyWith(
        dateTimeModified: Value(DateTime.now()),
        walletFk: toWalletPk,
      ));
    }
    await updateBatchTransactionsOnly(allTransactionsToUpdate);
    return true;
  }

  Stream<TotalWithCount?> watchTotalWithCountOfWallet({
    bool? isIncome = null,
    DateTime? startDate,
    required AllWallets allWallets,
    bool followCustomPeriodCycle = false,
    String cycleSettingsExtension = "",
    SearchFilters? searchFilters,
    DateTimeRange? forcedDateTimeRange,
    bool includeBalanceCorrection = false,
    bool onlyIncomeAndExpense = false, //Remove loan and balance corrections
    bool useAbsoluteSum = false,
  }) {
    // we have to convert currencies to account for all wallets
    List<Stream<TotalWithCount?>> mergedStreams = [];
    for (TransactionWallet wallet in allWallets.list) {
      final totalAmt = useAbsoluteSum
          ? transactions.amount
              .abs()
              .sum(filter: transactions.paid.equals(true))
          : transactions.amount.sum(filter: transactions.paid.equals(true));
      final totalCount = transactions.transactionPk.count();
      final query = selectOnly(transactions)
        ..addColumns([totalAmt, totalCount])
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
            (onlyShowIfNotBalanceCorrection(transactions, isIncome) |
                Constant(includeBalanceCorrection)) &
            onlyShowIfOnlyExpenseAndIncome(transactions, onlyIncomeAndExpense) &
            onlyShowIfFollowCustomPeriodCycle(
              transactions,
              followCustomPeriodCycle,
              cycleSettingsExtension: cycleSettingsExtension,
              forcedDateTimeRange: forcedDateTimeRange,
            ) &
            onlyShowBasedOnTimeRange(transactions, startDate, null, null) &
            onlyShowBasedOnIncome(transactions, isIncome));
      mergedStreams.add(query
          .map((row) => TotalWithCount(
              total: (row.read(totalAmt) ?? 0) *
                  (amountRatioToPrimaryCurrency(allWallets, wallet.currency)),
              count: row.read(totalCount) ?? 0))
          .watchSingle());
    }
    return totalTotalWithCountStream(mergedStreams);
  }

  Stream<double?> watchTotalOfWalletNoConversion(
    String walletPk, {
    bool? isIncome = null,
    DateTime? startDate,
  }) {
    final totalAmt =
        transactions.amount.sum(filter: transactions.paid.equals(true));
    final query = selectOnly(transactions)
      ..addColumns([totalAmt])
      ..where((startDate == null
              ? Constant(true)
              : transactions.dateCreated.isBiggerThanValue(startDate)) &
          onlyShowBasedOnIncome(transactions, isIncome) &
          transactions.walletFk.equals(walletPk) &
          onlyShowIfNotBalanceCorrection(transactions, isIncome));
    return query.map((row) => row.read(totalAmt)).watchSingleOrNull();
  }
}
