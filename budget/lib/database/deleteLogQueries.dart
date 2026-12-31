part of 'tables.dart';

// The log of what was deleted.
extension DeleteLogQueries on FinanceDatabase {
  Future<List<DeleteLog>> getAllNewDeleteLogs(DateTime lastSynced) async {
    return (select(deleteLogs)
          ..where(
              (tbl) => tbl.dateTimeModified.isBiggerOrEqualValue(lastSynced)))
        .get();
  }

  Future<List<DeleteLog>> getAllDeleteLogs() async {
    return select(deleteLogs).get();
  }

  Stream<List<DeleteLog>> watchAllDeleteLogs() {
    return (select(deleteLogs)).watch();
  }

  Future<bool> createDeleteLog(DeleteLogType type, String deletedPk,
      {Transaction? transaction}) async {
    if (type == DeleteLogType.Transaction) {
      Transaction? transactionToDelete =
          await database.tryGetTransactionFromPk(deletedPk);
      if (transactionToDelete != null)
        addTransactionToRecentlyDeleted(transactionToDelete, save: true);
    }
    await into(deleteLogs).insert(
      DeleteLogsCompanion.insert(
        type: type,
        entryPk: deletedPk,
        dateTimeModified: Value(DateTime.now()),
      ),
    );
    // print((await getAllDeleteLogs()).length);
    return true;
  }

  Future<bool> createDeleteLogs(
      DeleteLogType type, List<String> deletedPks) async {
    List<DeleteLogsCompanion> deleteLogsToInsert = [];
    Map<String, Transaction?> fetchedTransactions = {};

    await Future.wait(deletedPks.map((deletePk) async {
      deleteLogsToInsert.add(
        DeleteLogsCompanion.insert(
          type: type,
          entryPk: deletePk,
          dateTimeModified: Value(DateTime.now()),
        ),
      );
      if (type == DeleteLogType.Transaction) {
        Transaction? transactionToDelete =
            await database.tryGetTransactionFromPk(deletePk);
        fetchedTransactions[deletePk] = transactionToDelete;
      }
    }));

    fetchedTransactions.forEach((deletePk, transactionToDelete) {
      if (transactionToDelete != null)
        addTransactionToRecentlyDeleted(transactionToDelete, save: false);
    });
    saveRecentlyDeletedTransactions();

    await database.batch((batch) {
      batch.insertAll(deleteLogs, deleteLogsToInsert, mode: InsertMode.replace);
    });

    return true;
  }

  Future deleteDeleteLog(String deleteLogPk) async {
    return (delete(deleteLogs)..where((t) => t.deleteLogPk.equals(deleteLogPk)))
        .go();
  }

  Future<int> deleteAllDeleteLogs() async {
    return await delete(deleteLogs).go();
  }
}
