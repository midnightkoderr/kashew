import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/repeatDates.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/struct/initializeNotifications.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/selectAmount.dart';
import 'package:budget/widgets/settleLoanPopup.dart';
import 'package:budget/widgets/selectedTransactionsAppBar.dart';
import 'package:budget/widgets/transactionEntry/transactionLabel.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:provider/provider.dart';

Future createNewSubscriptionTransaction(
    BuildContext context, Transaction transaction,
    {String? closelyRelatedPairedTransactionFk}) async {
  if (transaction.createdAnotherFutureTransaction == false) {
    if (transaction.type == TransactionSpecialType.subscription ||
        transaction.type == TransactionSpecialType.repetitive) {
      int yearOffset = 0;
      int monthOffset = 0;
      int dayOffset = 0;
      if (transaction.reoccurrence == BudgetReoccurence.yearly) {
        yearOffset = transaction.periodLength ?? 0;
      } else if (transaction.reoccurrence == BudgetReoccurence.monthly) {
        monthOffset = transaction.periodLength ?? 0;
      } else if (transaction.reoccurrence == BudgetReoccurence.weekly) {
        dayOffset = (transaction.periodLength ?? 0) * 7;
      } else if (transaction.reoccurrence == BudgetReoccurence.daily) {
        dayOffset = transaction.periodLength ?? 0;
      }
      DateTime newDate = RepeatDates.next(
        transaction.dateCreated,
        years: yearOffset,
        months: monthOffset,
        days: dayOffset,
        anchorDay: await getRepeatAnchorDay(transaction),
      );

      // After end date
      if (transaction.endDate != null &&
          RepeatDates.isAfterEnd(newDate, transaction.endDate!)) {
        String transactionName = await getTransactionLabel(transaction);
        openSnackbar(
          SnackbarMessage(
            title: "end-date-reached".tr(),
            description: "for".tr().capitalizeFirst + " " + transactionName,
            icon: appStateSettings["outlinedIcons"]
                ? Icons.event_available_outlined
                : Icons.event_available_rounded,
          ),
        );
        return;
      }

      //Goal reached
      Transaction? goalTransaction = transaction.endDate == null
          ? await _getTransactionForGoal(transaction)
          : null;
      if (goalTransaction != null) {
        AllWallets allWallets = Provider.of<AllWallets>(context, listen: false);
        Objective objective =
            await database.getObjectiveInstance(goalTransaction.objectiveFk!);
        double total = (await database.getTotalTowardsObjective(allWallets,
                goalTransaction.objectiveFk!, objective.type)) ??
            0;

        // The halves of a transfer are paid one after the other. Both have to
        // stop at the same time, so count the other half as paid already
        Transaction? saved =
            await database.tryGetTransactionFromPk(transaction.transactionPk);
        Transaction? savedForGoal = await database
            .tryGetTransactionFromPk(goalTransaction.transactionPk);
        if (saved?.paid == true && savedForGoal?.paid == false) {
          total += goalTransaction.amount *
              amountRatioToPrimaryCurrencyGivenPk(
                  allWallets, goalTransaction.walletFk);
        }

        double goal = objectiveAmountToPrimaryCurrency(allWallets, objective);
        // Less than a hundredth is only a rounding error
        bool goalReached =
            (objective.income ? total : -total) >= goal - 0.005;

        if (goalReached) {
          openSnackbar(
            SnackbarMessage(
              title: "goal-reached".tr(),
              description: "for".tr().capitalizeFirst + " " + objective.name,
              icon: appStateSettings["outlinedIcons"]
                  ? Icons.event_available_outlined
                  : Icons.event_available_rounded,
            ),
          );
          return;
        }
      }

      Transaction newTransaction = transaction.copyWith(
        paid: false,
        transactionPk: updatePredictableKey(transaction.transactionPk),
        dateCreated: newDate,
        createdAnotherFutureTransaction: Value(false),
        pairedTransactionFk: closelyRelatedPairedTransactionFk != null
            ? Value(updatePredictableKey(closelyRelatedPairedTransactionFk))
            : Value(null),
      );
      await database.createOrUpdateTransaction(insert: false, newTransaction);
      String transactionName = await getTransactionLabel(transaction);
      openSnackbar(
        SnackbarMessage(
          title: (transaction.income ? "deposited".tr() : "paid".tr()) +
              ": " +
              transactionName,
          description: "created-new-for".tr() +
              " " +
              getWordedDateShort(newDate, lowerCaseTodayTomorrow: true),
          icon: appStateSettings["outlinedIcons"]
              ? Icons.event_repeat_outlined
              : Icons.event_repeat_rounded,
          onTap: () {
            pushRoute(
              context,
              AddTransactionPage(
                transaction: newTransaction,
                routesToPopAfterDelete: RoutesToPopAfterDelete.One,
              ),
            );
          },
        ),
      );
    }
  }
}

// The transaction that counts toward a goal: this one, or the other half when it
// is a transfer. Null when there is no goal
Future<Transaction?> _getTransactionForGoal(Transaction transaction) async {
  if (transaction.objectiveFk != null) return transaction;
  if (transaction.categoryFk != "0") return null;
  Transaction? otherHalf = await database
      .getCloselyRelatedBalanceCorrectionTransaction(transaction);
  return otherHalf?.objectiveFk == null ? null : otherHalf;
}

// The day of the month this repeating transaction was set up with, see RepeatDates
Future<int> getRepeatAnchorDay(Transaction transaction) async {
  DateTime date = transaction.dateCreated;
  if (RepeatDates.isLastDayOfMonth(date) == false) return date.day;
  List<Transaction> earlier = await database
      .getTransactionsFromPks(getEarlierPredictableKeys(transaction.transactionPk));
  return RepeatDates.anchorDay(date, [
    for (Transaction transaction in earlier) ...[
      transaction.dateCreated,
      if (transaction.originalDateDue != null) transaction.originalDateDue!,
    ]
  ]);
}

int? countTransactionOccurrences({
  required TransactionSpecialType? type,
  required BudgetReoccurence? reoccurrence,
  required int? periodLength,
  required DateTime dateCreated,
  required DateTime? endDate,
}) {
  if (type != TransactionSpecialType.subscription &&
      type != TransactionSpecialType.repetitive) {
    return null;
  }
  if (endDate == null ||
      reoccurrence == null ||
      reoccurrence == BudgetReoccurence.custom ||
      periodLength == null) return null;

  int yearOffset = 0;
  int monthOffset = 0;
  int dayOffset = 0;

  if (reoccurrence == BudgetReoccurence.yearly) {
    yearOffset = periodLength;
  } else if (reoccurrence == BudgetReoccurence.monthly) {
    monthOffset = periodLength;
  } else if (reoccurrence == BudgetReoccurence.weekly) {
    dayOffset = periodLength * 7;
  } else if (reoccurrence == BudgetReoccurence.daily) {
    dayOffset = periodLength;
  }

  return RepeatDates.count(dateCreated, endDate,
      years: yearOffset, months: monthOffset, days: dayOffset);
}

// We create a predictable key when a new repeat transaction is made
// So that when we sync, if the sync client syncs later but it was already automatically marked as paid
// It won't create a new entry (with a random key), it will just replace the entry that we predictably created
// with this key algorithm
// t.l.d.r: it prevents transactions from being duplicated with syncing and auto payments
String updatePredictableKey(String originalKey) {
  if (originalKey.contains("::predict::")) {
    try {
      List<String> parts = originalKey.split("::predict::");
      int currentNumber = int.parse(parts[1]);
      int newNumber = currentNumber + 1;

      return "${parts[0]}::predict::$newNumber";
    } catch (e) {
      print("Error creating predictable key! " + e.toString());
      return uuid.v4();
    }
  } else {
    return "$originalKey::predict::1";
  }
}

// The keys of the transactions this one was repeated from, see updatePredictableKey
List<String> getEarlierPredictableKeys(String key) {
  List<String> parts = key.split("::predict::");
  int? number = parts.length == 2 ? int.tryParse(parts[1]) : null;
  if (number == null) return [];
  return [
    parts[0],
    // The most recent ones are enough
    for (int i = number - 1; i > 0 && i >= number - 60; i--)
      "${parts[0]}::predict::$i",
  ];
}

Future openPayPopup(
  BuildContext context,
  Transaction transaction, {
  Function? runBefore,
}) async {
  String transactionName = await getTransactionLabel(transaction);
  int? numberRepeats = transaction.createdAnotherFutureTransaction == true
      ? null
      : countTransactionOccurrences(
          type: transaction.type,
          reoccurrence: transaction.reoccurrence,
          periodLength: transaction.periodLength,
          dateCreated: transaction.dateCreated,
          endDate: transaction.endDate,
        );
  String repeatsLeftLabel = numberRepeats == null
      ? ""
      : "\n× " +
          numberRepeats.toString() +
          " " +
          "remain".tr() +
          " " +
          "until".tr() +
          " " +
          getWordedDateShort(transaction.endDate ?? DateTime.now(),
              includeYear: transaction.endDate?.year != DateTime.now().year);
  return await openPopup(
    context,
    icon: appStateSettings["outlinedIcons"]
        ? Icons.check_circle_outlined
        : Icons.check_circle_rounded,
    title: (transaction.income ? "deposit".tr() : "pay".tr()) + "?",
    subtitle: transactionName,
    description: (transaction.income
            ? "deposit-description".tr()
            : "pay-description".tr()) +
        repeatsLeftLabel,
    onCancelLabel: "cancel".tr().tr(),
    onCancel: () {
      popRoute(context, false);
    },
    onExtraLabel: "skip".tr(),
    onExtra: () async {
      if (runBefore != null) await runBefore();
      popRoute(context);
      await markAsSkipped(
        transaction: transaction,
      );
    },
    onSubmitLabel: transaction.income ? "deposit".tr() : "pay".tr(),
    onSubmit: () async {
      if (runBefore != null) await runBefore();
      //double amount = transaction.amount;
      // if (transaction.amount == 0) {
      //   amount = await openBottomSheet(
      //     context,
      //     fullSnap: true,
      //     PopupFramework(
      //       title: "enter-amount".tr(),
      //       underTitleSpace: false,
      //       child: SelectAmount(
      //         setSelectedAmount: (_, __) {},
      //         nextLabel: "set-amount".tr(),
      //         popWithAmount: true,
      //       ),
      //     ),
      //   );
      //   amount = amount.abs() * (transaction.income ? 1 : -1);
      // }
      popRoute(context);
      await markAsPaid(
        transaction: transaction,
      );
    },
  );
}

Future markAsPaid({
  required Transaction transaction,
  // Avoid infinite recursion
  bool updatingCloselyRelated = false,
}) async {
  String? closelyRelatedPairedTransactionFk;
  if (updatingCloselyRelated == false && transaction.categoryFk == "0") {
    Transaction? closelyRelatedTransferCorrectionTransaction = await database
        .getCloselyRelatedBalanceCorrectionTransaction(transaction);
    if (closelyRelatedTransferCorrectionTransaction != null) {
      await markAsPaid(
        transaction: closelyRelatedTransferCorrectionTransaction,
        updatingCloselyRelated: true,
      );
      closelyRelatedPairedTransactionFk =
          closelyRelatedTransferCorrectionTransaction.transactionPk;
    }
  }
  Transaction transactionNew = transaction.copyWith(
    paid: true,
    dateCreated:
        appStateSettings["markAsPaidOnOriginalDay"] ? null : DateTime.now(),
    createdAnotherFutureTransaction: Value(true),
    originalDateDue: Value(transaction.dateCreated),
  );
  await database.createOrUpdateTransaction(transactionNew);
  await createNewSubscriptionTransaction(
    navigatorKey.currentContext!,
    transaction,
    closelyRelatedPairedTransactionFk: closelyRelatedPairedTransactionFk,
  );
  await setUpcomingNotifications(navigatorKey.currentContext!);
}

Future markAsSkipped({
  required Transaction transaction,
  // Avoid infinite recursion
  bool updatingCloselyRelated = false,
}) async {
  String? closelyRelatedPairedTransactionFk;
  if (updatingCloselyRelated == false && transaction.categoryFk == "0") {
    Transaction? closelyRelatedTransferCorrectionTransaction = await database
        .getCloselyRelatedBalanceCorrectionTransaction(transaction);
    if (closelyRelatedTransferCorrectionTransaction != null) {
      await markAsSkipped(
        transaction: closelyRelatedTransferCorrectionTransaction,
        updatingCloselyRelated: true,
      );
      closelyRelatedPairedTransactionFk =
          closelyRelatedTransferCorrectionTransaction.transactionPk;
    }
  }
  Transaction transactionNew = transaction.copyWith(
    skipPaid: true,
    dateCreated: DateTime.now(),
    createdAnotherFutureTransaction: Value(true),
  );
  await database.createOrUpdateTransaction(transactionNew);
  await createNewSubscriptionTransaction(
    navigatorKey.currentContext!,
    transaction,
    closelyRelatedPairedTransactionFk: closelyRelatedPairedTransactionFk,
  );
  await setUpcomingNotifications(navigatorKey.currentContext!);
}

// A one-time loan becomes a long-term loan with two records: the loan itself and
// what was paid back. `amount` is in the currency of `walletFk`
Future<void> _recordLoanRepayment(
  Transaction transaction, {
  required double amount,
  required String walletFk,
  required DateTime date,
  required bool isSettled,
}) async {
  TransactionCategory category =
      await database.getCategory(transaction.categoryFk).$2;
  String transactionLabel = getTransactionLabelSync(transaction, category);
  int numberOfObjectives = (await database.getTotalCountOfObjectives(
          objectiveType: ObjectiveType.loan))[0] ??
      0;
  await database.transaction(() async {
    // Invert the amount, because the objective is of opposite polarity of the current transaction
    // Borrowed is considered positive
    // Lent is considered negative
    int? rowId = await database.createOrUpdateObjective(
      Objective(
        amount: 0,
        income: !transaction.income,
        objectivePk: "-1",
        name: transactionLabel,
        order: numberOfObjectives,
        dateCreated: transaction.dateCreated,
        pinned: false,
        walletFk: transaction.walletFk,
        iconName: category.iconName,
        emojiIconName: category.emojiIconName,
        colour: category.colour,
        type: ObjectiveType.loan,
        archived: isSettled,
      ),
      insert: true,
    );
    final Objective objectiveJustAdded =
        await database.getObjectiveFromRowId(rowId);
    // Set up the initial amount
    await database.createOrUpdateTransaction(
      transaction.copyWith(
        type: Value(null),
        objectiveLoanFk: Value(objectiveJustAdded.objectivePk),
        amount: transaction.amount,
        name: "initial-record".tr(),
      ),
    );
    // Add the payment/record
    // Inverse polarity!
    await database.createOrUpdateTransaction(
      transaction.copyWith(
        type: Value(null),
        objectiveLoanFk: Value(objectiveJustAdded.objectivePk),
        income: !transaction.income,
        amount: amount.abs() * (!transaction.income ? 1 : -1),
        dateCreated: date,
        walletFk: walletFk,
      ),
      insert: true,
    );
  });
}

Future openPayDebtCreditPopup(
  BuildContext context,
  Transaction transaction, {
  Function? runBefore,
}) async {
  String transactionName = await getTransactionLabel(transaction);
  return await openPopup(
    context,
    icon: appStateSettings["outlinedIcons"]
        ? Icons.check_circle_outlined
        : Icons.check_circle_rounded,
    title: (transaction.type == TransactionSpecialType.credit
            ? "collect".tr()
            : transaction.type == TransactionSpecialType.debt
                ? "settled".tr()
                : "") +
        "?",
    subtitle: transactionName,
    description: transaction.type == TransactionSpecialType.credit
        ? "collect-description".tr()
        : transaction.type == TransactionSpecialType.debt
            ? "settle-description".tr()
            : "",
    onCancelLabel: "cancel".tr(),
    onCancel: () {
      popRoute(context, false);
    },
    onSubmitLabel: transaction.type == TransactionSpecialType.credit
        ? "collect-all".tr()
        : transaction.type == TransactionSpecialType.debt
            ? "settle-all".tr()
            : "",
    onSubmit: () async {
      AllWallets allWallets = Provider.of<AllWallets>(context, listen: false);
      TransactionWallet? wallet = allWallets.indexedByPk[transaction.walletFk];
      if (wallet == null) return;
      dynamic repayment = await openBottomSheet(
        context,
        SettleLoanPopup(
          title: transaction.type == TransactionSpecialType.credit
              ? "amount-collected".tr()
              : "amount-settled".tr(),
          buttonLabel: transaction.type == TransactionSpecialType.credit
              ? "collect-all".tr()
              : "settle-all".tr(),
          wallet: wallet,
        ),
      );
      if (repayment is! LoanRepayment) return;
      if (runBefore != null) await runBefore();
      popRoute(context, true);
      await _recordLoanRepayment(
        transaction,
        amount: transaction.amount.abs() *
            (amountRatioFromToCurrency(
                    wallet.currency ?? "", repayment.wallet.currency ?? "") ??
                1),
        walletFk: repayment.wallet.walletPk,
        date: repayment.date,
        isSettled: true,
      );
    },
    onExtraLabel2: transaction.type == TransactionSpecialType.credit
        ? "partially-collect".tr()
        : transaction.type == TransactionSpecialType.debt
            ? "partially-settle".tr()
            : "",
    onExtra2: () async {
      double selectedAmount = transaction.amount.abs();
      String selectedWalletFk = transaction.walletFk;

      dynamic result = await openBottomSheet(
        context,
        fullSnap: true,
        PopupFramework(
          title: transaction.type == TransactionSpecialType.credit
              ? "amount-collected".tr()
              : transaction.type == TransactionSpecialType.debt
                  ? "amount-settled".tr()
                  : "",
          hasPadding: false,
          underTitleSpace: false,
          child: SelectAmount(
            amountPassed: selectedAmount.toString(),
            padding: EdgeInsetsDirectional.symmetric(horizontal: 18),
            onlyShowCurrencyIcon: true,
            selectedWalletPk: selectedWalletFk,
            walletPkForCurrency: selectedWalletFk,
            setSelectedWalletPk: (walletFk) {
              selectedWalletFk = walletFk;
            },
            allowZero: true,
            allDecimals: true,
            convertToMoney: true,
            setSelectedAmount: (amount, __) {
              selectedAmount = amount;
            },
            next: () {
              popRoute(context, true);
            },
            nextLabel: "set-amount".tr(),
            currencyKey: null,
            enableWalletPicker: true,
          ),
        ),
      );
      if (selectedAmount == 0 || result != true) return;

      popRoute(context, true);

      await _recordLoanRepayment(
        transaction,
        amount: selectedAmount,
        walletFk: selectedWalletFk,
        date: DateTime.now(),
        isSettled: false,
      );
    },
  );
}

Future openRemoveSkipPopup(
  BuildContext context,
  Transaction transaction, {
  Function? runBefore,
}) async {
  String transactionName = await getTransactionLabel(transaction);
  return await openPopup(
    context,
    icon: appStateSettings["outlinedIcons"]
        ? Icons.unpublished_outlined
        : Icons.unpublished_rounded,
    title: "remove-skip".tr() + "?",
    subtitle: transactionName,
    description: "remove-skip-description".tr(),
    onCancelLabel: "cancel".tr(),
    onCancel: () {
      popRoute(context, false);
    },
    onSubmitLabel: "remove".tr(),
    onSubmit: () async {
      if (runBefore != null) await runBefore();

      Transaction transactionNew = transaction.copyWith(skipPaid: false);
      popRoute(context, true);
      await database.createOrUpdateTransaction(transactionNew);
      await setUpcomingNotifications(navigatorKey.currentContext!);
    },
  );
}

Future openUnpayPopup(
  BuildContext context,
  Transaction transaction, {
  Function? runBefore,
}) async {
  String transactionName = await getTransactionLabel(transaction);
  return await openPopup(context,
      icon: appStateSettings["outlinedIcons"]
          ? Icons.unpublished_outlined
          : Icons.unpublished_rounded,
      title: "remove-payment".tr() + "?",
      subtitle: transactionName,
      description: "remove-payment-description".tr(),
      onCancelLabel: "cancel".tr(),
      onCancel: () {
        popRoute(context, false);
      },
      onSubmitLabel: "remove".tr(),
      onSubmit: () async {
        if (runBefore != null) await runBefore();
        await database.deleteTransaction(transaction.transactionPk);
        Transaction transactionNew = transaction.copyWith(
          paid: false,
          sharedKey: Value(null),
          transactionOriginalOwnerEmail: Value(null),
          sharedDateUpdated: Value(null),
          sharedStatus: Value(null),
        );
        popRoute(context, true);
        await database.createOrUpdateTransaction(transactionNew);
        await setUpcomingNotifications(navigatorKey.currentContext!);
      });
}

Future openUnpayDebtCreditPopup(
  BuildContext context,
  Transaction transaction, {
  Function? runBefore,
}) async {
  String transactionName = await getTransactionLabel(transaction);
  return await openPopup(
    context,
    icon: appStateSettings["outlinedIcons"]
        ? Icons.unpublished_outlined
        : Icons.unpublished_rounded,
    title: "remove-payment".tr() + "?",
    subtitle: transactionName,
    description: "remove-payment-description".tr(),
    onCancelLabel: "cancel".tr(),
    onCancel: () {
      popRoute(context, false);
    },
    onSubmitLabel: "remove".tr(),
    onSubmit: () async {
      if (runBefore != null) await runBefore();
      Transaction transactionNew = transaction.copyWith(
        //we want it to count towards the total now - net is not zero
        paid: true,
      );
      popRoute(context, true);
      await database.createOrUpdateTransaction(transactionNew);
    },
  );
}

Future<bool> markSubscriptionsAsPaid(BuildContext context,
    {int? iteration}) async {
  if (appStateSettings["automaticallyPaySubscriptions"] ||
      appStateSettings["automaticallyPayRepetitive"]) {
    // Loop through, because a new one that was created automatically may be past due
    if (iteration != null && iteration > 50) {
      return true;
    }
    List<Transaction> subscriptions = [
      if (appStateSettings["automaticallyPaySubscriptions"])
        ...(await database.getAllSubscriptions().$2),
      if (appStateSettings["automaticallyPayRepetitive"])
        ...(await database.getAllOverdueRepetitiveTransactions().$2)
    ];

    // Handle creation of paired transfer entries
    Map<String, String> relatedMatchingPairs =
        findMatchingPairsPks(subscriptions);

    bool hasUpdatedASubscription = false;
    for (Transaction transaction in subscriptions) {
      // Only mark it as paid if it was not marked as unpaid at any point (createdAnotherFutureTransaction == false)
      // Add one minute so that if a notification is tapped right away, it will automatically be marked as paid since it will be overdue
      if (transaction.createdAnotherFutureTransaction != true &&
          transaction.dateCreated
              .isBefore(DateTime.now().add(Duration(minutes: 1)))) {
        hasUpdatedASubscription = true;
        Transaction transactionNew = transaction.copyWith(
          paid: true,
          dateCreated: transaction.dateCreated,
          createdAnotherFutureTransaction: Value(true),
        );
        await database.createOrUpdateTransaction(transactionNew);
        if (transaction.categoryFk == "0" &&
            transaction.pairedTransactionFk != null &&
            relatedMatchingPairs[transaction.pairedTransactionFk] != null) {
          // print("PAIR:" +
          //     relatedMatchingPairs[transaction.transactionPk].toString());
          await createNewSubscriptionTransaction(context, transaction,
              closelyRelatedPairedTransactionFk:
                  relatedMatchingPairs[transaction.transactionPk]);
        } else {
          await createNewSubscriptionTransaction(context, transaction);
        }
      }
    }
    if (hasUpdatedASubscription) {
      await markSubscriptionsAsPaid(context, iteration: (iteration ?? 0) + 1);
    }
    print("Automatically paid subscriptions with iteration: " +
        iteration.toString());
  }
  return true;
}

Future<bool> markUpcomingAsPaid() async {
  if (appStateSettings["automaticallyPayUpcoming"]) {
    List<Transaction> upcoming =
        await database.getAllOverdueUpcomingTransactions().$2;
    for (Transaction transaction in upcoming) {
      // Only mark it as paid if it was not marked as unpaid at any point (createdAnotherFutureTransaction == false)
      // Add one minute so that if a notification is tapped right away, it will automatically be marked as paid since it will be overdue
      if (transaction.createdAnotherFutureTransaction != true &&
          transaction.dateCreated
              .isBefore(DateTime.now().add(Duration(minutes: 1)))) {
        Transaction transactionNew = transaction.copyWith(
          paid: true,
          dateCreated: transaction.dateCreated,
        );
        await database.createOrUpdateTransaction(transactionNew);
      }
    }
    print("Automatically paid upcoming transactions");
  }
  return true;
}
