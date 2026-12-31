import 'package:budget/database/tables.dart';
import 'package:budget/pages/addWalletPage.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:drift/drift.dart' show Value;

// Turns an expense into a transfer to the card, so only what was bought with the
// card counts as spending. The expense becomes the half that leaves the bank.
Future<void> changeToBillPayment(
  AllWallets allWallets,
  Transaction expense,
  TransactionWallet card,
) async {
  await initializeBalanceCorrectionCategory();
  final double cardAmount = expense.amount.abs() *
      (amountRatioFromToCurrency(
              allWallets.indexedByPk[expense.walletFk]!.currency!,
              card.currency!) ??
          1);
  await database.transaction(() async {
    await database.createOrUpdateTransaction(
      expense.copyWith(
        categoryFk: "0",
        subCategoryFk: Value(null),
        // A transfer is not spending, so it can't belong to these
        sharedReferenceBudgetPk: Value(null),
        objectiveFk: Value(null),
        budgetFksExclude: Value(null),
      ),
      originalTransaction: expense,
    );
    await createCorrectionTransaction(
      cardAmount,
      card,
      pairedTransactionFk: expense.transactionPk,
      dateTime: expense.dateCreated,
      title: expense.name,
      note: expense.note,
    );
  });
}
