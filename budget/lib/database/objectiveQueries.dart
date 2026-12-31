part of 'tables.dart';

// Goals and long-term loans, which are both objectives.
extension ObjectiveQueries on FinanceDatabase {
  Stream<List<Objective>> watchAllObjectives({
    String? searchFor,
    int? limit,
    int? offset,
    bool? isIncome,
    bool hideArchived = false,
    bool archivedLast = false,
    required ObjectiveType objectiveType,

    //If null - include both, if true - only difference, if false - no difference
    bool? showDifferenceLoans = null,
  }) {
    return (select(objectives)
          ..where((i) =>
              (hideArchived == true
                  ? i.archived.equals(false)
                  : Constant(true)) &
              (showDifferenceLoans == null
                  ? Constant(true)
                  : getIsDifferenceOnlyLoanFromTable(i)
                      .equals(showDifferenceLoans)) &
              i.type.equals(objectiveType.index) &
              onlyShowBasedOnIncomeObjective(i, isIncome) &
              (searchFor == null
                  ? Constant(true)
                  : i.name
                      .collate(Collate.noCase)
                      .like("%" + (searchFor) + "%")))
          ..orderBy([
            if (archivedLast) (i) => OrderingTerm.asc(i.archived),
            (i) => OrderingTerm.asc(i.order),
          ]))
        .watch();
  }

  Future<List<Objective>> getAllObjectives(
      {required ObjectiveType objectiveType,
      bool? showDifferenceLoans,
      bool? isArchived}) {
    return (select(objectives)
          ..where((t) =>
              t.type.equals(objectiveType.index) &
              (isArchived == null
                  ? Constant(true)
                  : t.archived.equals(isArchived)) &
              (showDifferenceLoans == null
                  ? Constant(true)
                  : getIsDifferenceOnlyLoanFromTable(objectives)
                      .equals(showDifferenceLoans)))
          ..orderBy([(c) => OrderingTerm.asc(c.order)]))
        .get();
  }

  Future<List<Objective>> getAllObjectivesWithoutType() {
    return (select(objectives)..orderBy([(c) => OrderingTerm.asc(c.order)]))
        .get();
  }

  (Stream<List<Objective>>, Future<List<Objective>>) getAllPinnedObjectives(
      {int? limit,
      int? offset,
      required ObjectiveType objectiveType,
      bool? showDifferenceLoans}) {
    final query = (select(objectives)
      ..where((tbl) =>
          (showDifferenceLoans == null
              ? Constant(true)
              : getIsDifferenceOnlyLoanFromTable(tbl)
                  .equals(showDifferenceLoans)) &
          tbl.type.equals(objectiveType.index) &
          tbl.pinned.equals(true))
      ..orderBy([(b) => OrderingTerm.asc(b.order)])
      ..limit(limit ?? DEFAULT_LIMIT, offset: offset ?? DEFAULT_OFFSET));
    return (query.watch(), query.get());
  }

  Stream<Objective> getObjective(String objectivePk) {
    return (select(objectives)..where((o) => o.objectivePk.equals(objectivePk)))
        .watchSingle();
  }

  Future<Objective> getObjectiveInstance(String objectivePk) {
    return (select(objectives)..where((t) => t.objectivePk.equals(objectivePk)))
        .getSingle();
  }

  Future<Objective> getObjectiveFromRowId(int rowId) {
    return (select(objectives)..where((t) => t.rowId.equals(rowId)))
        .getSingle();
  }

  // getIsDifferenceOnlyLoan(objective)
  // This defines what a difference only loan can be
  Expression<bool> getIsDifferenceOnlyLoanFromTable($ObjectivesTable o) {
    if (appStateSettings["longTermLoansDifferenceFeature"] == false)
      return Constant(false);
    return o.amount.equals(-1) & o.type.equals(ObjectiveType.loan.index);
  }

  Future<Objective?> getPersonsLongTermDifferenceLoanInstance(
      String personName) {
    return (select(objectives)
          ..where((o) =>
              (o.name.trim().lower().equals(personName.trim().toLowerCase()) |
                  o.name.equals(personName)) &
              getIsDifferenceOnlyLoanFromTable(o)))
        .getSingleOrNull();
  }

  //create or update a new objective
  Future<int> createOrUpdateObjective(Objective objective,
      {DateTime? customDateTimeModified, bool insert = false}) async {
    objective = objective.copyWith(name: objective.name.trim());
    objective = objective.copyWith(
        dateTimeModified: Value(customDateTimeModified ?? DateTime.now()));
    ObjectivesCompanion companionToInsert = objective.toCompanion(true);

    if (insert) {
      // Use auto incremented ID when inserting
      companionToInsert =
          companionToInsert.copyWith(objectivePk: Value.absent());

      // Objective loans should always have offset of 0 when inserted for the first time
      if (objective.type == ObjectiveType.loan &&
          getIsDifferenceOnlyLoan(objective) == false) {
        companionToInsert = companionToInsert.copyWith(amount: Value(0));
      }

      // If homepage section disabled and user added an objective, enable homepage section
      // if (appStateSettings[objective.type == ObjectiveType.goal
      //             ? "showObjectives"
      //             : "showObjectiveLoans"] ==
      //         false &&
      //     objective.pinned == true) {
      //   int amountObjectives =
      //       (await getAllObjectives(objectiveType: objective.type)).length;
      //   if (amountObjectives <= 0) {
      //     await updateSettings(
      //       objective.type == ObjectiveType.goal
      //           ? "showObjectives"
      //           : "showObjectiveLoans",
      //       true,
      //       updateGlobalState: false,
      //       pagesNeedingRefresh: [0],
      //     );
      //     await updateSettings(
      //       objective.type == ObjectiveType.goal
      //           ? "showObjectivesFullScreen"
      //           : "showObjectivesFullScreen",
      //       true,
      //       updateGlobalState: false,
      //       pagesNeedingRefresh: [0],
      //     );
      //   }
      // }
    }

    return into(objectives)
        .insert((companionToInsert), mode: InsertMode.insertOrReplace);
  }

  Future moveObjective(String objectivePk, int newPosition, int oldPosition,
      {required ObjectiveType objectiveType}) async {
    List<Objective> objectivesList = await (select(objectives)
          ..where((t) => t.type.equals(objectiveType.index))
          ..orderBy([(b) => OrderingTerm.asc(b.order)]))
        .get();

    await batch((batch) {
      if (newPosition > oldPosition) {
        for (Objective objective in objectivesList) {
          batch.update(
            objectives,
            ObjectivesCompanion(
              order: Value(objective.order - 1),
              dateTimeModified: Value(DateTime.now()),
            ),
            where: (b) =>
                b.objectivePk.equals(objective.objectivePk) &
                b.order.isBiggerOrEqualValue(oldPosition) &
                b.order.isSmallerOrEqualValue(newPosition),
          );
        }
      } else {
        for (Objective objective in objectivesList) {
          batch.update(
            objectives,
            ObjectivesCompanion(
              order: Value(objective.order + 1),
              dateTimeModified: Value(DateTime.now()),
            ),
            where: (b) =>
                b.objectivePk.equals(objective.objectivePk) &
                b.order.isBiggerOrEqualValue(newPosition) &
                b.order.isSmallerOrEqualValue(oldPosition),
          );
        }
      }
      batch.update(
        objectives,
        ObjectivesCompanion(
          order: Value(newPosition),
          dateTimeModified: Value(DateTime.now()),
        ),
        where: (b) => b.objectivePk.equals(objectivePk),
      );
    });
  }

  Future<bool> shiftObjectives(int direction, int pastIndexIncluding,
      {required ObjectiveType objectiveType}) async {
    List<Objective> objectivesList = await (select(objectives)
          ..where((t) => t.type.equals(objectiveType.index))
          ..orderBy([(b) => OrderingTerm.asc(b.order)]))
        .get();
    if (direction == -1 || direction == 1) {
      for (Objective objective in objectivesList) {
        await (update(objectives)
              ..where(
                (b) =>
                    b.order.isBiggerOrEqualValue(pastIndexIncluding) &
                    b.objectivePk.equals(objective.objectivePk),
              ))
            .write(
          ObjectivesCompanion(
            order: Value(objective.order + direction),
            dateTimeModified: Value(DateTime.now()),
          ),
        );
      }
    } else {
      return false;
    }
    return true;
  }

  Future<bool> fixOrderObjectives(
      {required ObjectiveType objectiveType}) async {
    List<Objective> objectivesList = await (select(objectives)
          ..where((t) => t.type.equals(objectiveType.index))
          ..orderBy([(t) => OrderingTerm.asc(t.order)]))
        .get();
    bool requiresUpdate = false;
    for (int i = 0; i < objectivesList.length; i++) {
      if (objectivesList[i].order != i && requiresUpdate == false)
        requiresUpdate = true;
      objectivesList[i] = objectivesList[i].copyWith(
        order: i,
        // Don't update the dateTimeModified, opening the page will cause them all to have a new dateTimeModified... when something was actually not modified
        // dateTimeModified: Value(DateTime.now()),
      );
    }
    if (requiresUpdate) {
      print("Fixing order for objectives");
      await batch((batch) {
        batch.insertAll(objectives, objectivesList, mode: InsertMode.replace);
      });
    }
    return true;
  }

  Future<int> deleteObjective(context, Objective objective) async {
    // Clear the objective the transactions are added to
    List<Transaction> transactionsAddedToThisObjective =
        await getAllTransactionsBelongingToObjective(objective.objectivePk);
    await moveTransactionsToObjective(
        transactionsAddedToThisObjective, null, ObjectiveType.goal);
    await moveTransactionsToObjective(
        transactionsAddedToThisObjective, null, ObjectiveType.loan);

    await shiftObjectives(-1, objective.order, objectiveType: objective.type);
    await createDeleteLog(DeleteLogType.Objective, objective.objectivePk);
    return (delete(objectives)
          ..where((b) => b.objectivePk.equals(objective.objectivePk)))
        .go();
  }

  Future forceDeleteObjectives(List<String> objectivePks) async {
    return (delete(objectives)..where((t) => t.objectivePk.isIn(objectivePks)))
        .go();
  }

  Future<List<Transaction>> getAllTransactionsBelongingToObjective(
      String objectivePk) {
    return (select(transactions)
          ..where((tbl) {
            return tbl.objectiveFk.equals(objectivePk) |
                tbl.objectiveLoanFk.equals(objectivePk);
          })
          ..orderBy([(t) => OrderingTerm.desc(t.dateCreated)]))
        .get();
  }

  // The next unpaid repeating transactions that count toward a goal,
  // such as the monthly transfer of a sinking fund, soonest first
  Stream<List<Transaction>> watchUpcomingRepeatingTransactionsOfObjective(
      String objectivePk) {
    final query = select(transactions)
      ..orderBy([(t) => OrderingTerm.asc(t.dateCreated)])
      ..where(
        (transaction) =>
            transactions.objectiveFk.equals(objectivePk) &
            transactions.paid.equals(false) &
            transactions.skipPaid.equals(false) &
            (transactions.type
                    .equals(TransactionSpecialType.subscription.index) |
                transactions.type
                    .equals(TransactionSpecialType.repetitive.index)),
      );
    return query.watch();
  }

  Future<int> moveTransactionsToObjective(List<Transaction> transactionsToMove,
      String? objectivePk, ObjectiveType objectiveType) async {
    List<Transaction> allTransactionsToUpdate = [];
    for (Transaction transaction in transactionsToMove) {
      if (objectiveType == ObjectiveType.goal) {
        if (objectivePk == null) {
          transaction = transaction.copyWith(
            objectiveFk: Value(null),
          );
        } else {
          transaction = transaction.copyWith(
            objectiveFk: Value(objectivePk),
            objectiveLoanFk: Value(null),
          );
        }
      } else if (objectiveType == ObjectiveType.loan) {
        if (objectivePk == null) {
          transaction = transaction.copyWith(
            objectiveLoanFk: Value(null),
          );
        } else {
          transaction = transaction.copyWith(
            objectiveFk: Value(null),
            objectiveLoanFk: Value(objectivePk),
          );
        }
      }

      transaction = cleanseTransactionForLongTermLoan(transaction);

      transaction = transaction.copyWith(
        dateTimeModified: Value(DateTime.now()),
      );

      allTransactionsToUpdate.add(transaction);
    }
    await updateBatchTransactionsOnly(allTransactionsToUpdate);
    return allTransactionsToUpdate.length;
  }

  Future<List<int?>> getTotalCountOfObjectives(
      {required ObjectiveType objectiveType}) async {
    final totalCount = objectives.objectivePk.count();
    final query = selectOnly(objectives)
      ..where(objectives.type.equals(objectiveType.index))
      ..addColumns([totalCount]);
    return query.map((row) => row.read(totalCount)).get();
  }

  (Stream<int?>, Future<int?>) getTotalCountOfTransactionsInObjective(
      String objectivePk) {
    final totalCount = transactions.transactionPk.count();
    final query = selectOnly(transactions)
      ..where(transactions.objectiveFk.equals(objectivePk) |
          transactions.objectiveLoanFk.equals(objectivePk))
      ..addColumns([totalCount]);
    final result = query.map((row) => row.read(totalCount));
    return (result.watchSingle(), result.getSingle());
  }

  Stream<double?> watchTotalAmountObjectiveLoan(
      AllWallets allWallets, Objective objective) {
    List<Stream<double?>> mergedStreams = [];
    for (TransactionWallet wallet in allWallets.list) {
      final totalAmt =
          transactions.amount.sum(filter: transactions.paid.equals(true));
      JoinedSelectStatement<$TransactionsTable, Transaction> query;

      query = selectOnly(transactions)
        ..addColumns([totalAmt])
        ..where(transactions.objectiveLoanFk.equals(objective.objectivePk) &
            transactions.walletFk.equals(wallet.walletPk) &
            transactions.income.equals(!objective.income));

      mergedStreams.add(query
          .map(((row) =>
              (row.read(totalAmt) ?? 0) *
              (amountRatioToPrimaryCurrency(allWallets, wallet.currency))))
          .watchSingle());
    }
    return totalDoubleStream(mergedStreams);
  }

  Stream<double?> watchTotalTowardsObjective(
      AllWallets allWallets, Objective objective) {
    List<Stream<double?>> mergedStreams = [];
    for (TransactionWallet wallet in allWallets.list) {
      final totalAmt =
          transactions.amount.sum(filter: transactions.paid.equals(true));
      JoinedSelectStatement<$TransactionsTable, Transaction> query;

      query = selectOnly(transactions)
        ..addColumns([totalAmt])
        ..where((objective.type == ObjectiveType.loan
                ? transactions.objectiveLoanFk.equals(objective.objectivePk)
                : transactions.objectiveFk.equals(objective.objectivePk)) &
            transactions.walletFk.equals(wallet.walletPk));

      mergedStreams.add(query
          .map(((row) =>
              (row.read(totalAmt) ?? 0) *
              (amountRatioToPrimaryCurrency(allWallets, wallet.currency))))
          .watchSingle());
    }
    return totalDoubleStream(mergedStreams);
  }

  Future<double?> getTotalTowardsObjective(AllWallets allWallets,
      String objectivePk, ObjectiveType objectiveType) async {
    double totalAmount = 0;
    for (TransactionWallet wallet in allWallets.list) {
      final totalAmt =
          transactions.amount.sum(filter: transactions.paid.equals(true));
      JoinedSelectStatement<$TransactionsTable, Transaction> query;

      query = selectOnly(transactions)
        ..addColumns([totalAmt])
        ..where(
          (objectiveType == ObjectiveType.loan
                  ? transactions.objectiveLoanFk.equals(objectivePk)
                  : transactions.objectiveFk.equals(objectivePk)) &
              transactions.walletFk.equals(wallet.walletPk),
        );

      totalAmount += await query
          .map(((row) =>
              (row.read(totalAmt) ?? 0) *
              (amountRatioToPrimaryCurrency(allWallets, wallet.currency))))
          .getSingle();
    }
    return totalAmount;
  }
}
