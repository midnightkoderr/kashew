part of 'addTransactionPage.dart';

// Deleting transactions, and remembering their titles.

Future<bool> addAssociatedTitles(
    String selectedTitle, TransactionCategory selectedCategory) async {
  if (appStateSettings["autoAddAssociatedTitles"]) {
    try {
      TransactionAssociatedTitleWithCategory? foundTitle =
          (await database.getSimilarAssociatedTitles(
        title: selectedTitle,
        limit: 1,
      ))
              .firstOrNull;

      if (foundTitle?.type == TitleType.CategoryName ||
          foundTitle?.type == TitleType.SubCategoryName) {
        return false;
      }

      print("Found associated title: " + foundTitle.toString());

      if (foundTitle != null &&
          foundTitle.category.categoryPk == selectedCategory.categoryPk &&
          (foundTitle.partialTitleString?.trim() == selectedTitle.trim() ||
              (foundTitle.partialTitleString == null &&
                  foundTitle.title.title.trim() == selectedTitle.trim()))) {
        // If there is an existing title, move to top
        print("Already has this title, moving to top");

        // This is more efficient than shifting the associated title since this uses batching
        await database.deleteAssociatedTitle(
            foundTitle.title.associatedTitlePk, foundTitle.title.order);
        int length = await database.getAmountOfAssociatedTitles();
        await database.createOrUpdateAssociatedTitle(
            foundTitle.title.copyWith(order: length));
        return true;
      } else {
        // If there is no existing title, create one
        print("Creating new associated title");
        int length = await database.getAmountOfAssociatedTitles();
        await database.createOrUpdateAssociatedTitle(
          insert: true,
          TransactionAssociatedTitle(
            associatedTitlePk: "-1",
            categoryFk: selectedCategory.categoryPk,
            isExactMatch: false,
            title: selectedTitle.trim(),
            dateCreated: DateTime.now(),
            dateTimeModified: null,
            order: length,
          ),
        );
      }
    } catch (e) {
      print("Error adding associated title: " + e.toString());
    }
  }
  return true;
}

void deleteTransactionPopup(
  BuildContext context, {
  required Transaction transaction,
  required TransactionCategory? category,
  required RoutesToPopAfterDelete routesToPopAfterDelete,
}) async {
  String? transactionName =
      await getTransactionLabel(transaction, category: category);
  DeletePopupAction? action = await openDeletePopup(
    context,
    title: "delete-transaction-question".tr(),
    subtitle: transactionName,
  );
  if (action == DeletePopupAction.Delete) {
    await checkToDeleteCloselyRelatedBalanceCorrectionTransaction(context,
        transaction: transaction);
    if (routesToPopAfterDelete == RoutesToPopAfterDelete.All) {
      popAllRoutes(context);
    } else if (routesToPopAfterDelete == RoutesToPopAfterDelete.One) {
      popRoute(context);
    }
    openLoadingPopupTryCatch(() async {
      await database.deleteTransaction(transaction.transactionPk);
      openSnackbar(
        SnackbarMessage(
          title: "deleted-transaction".tr(),
          icon: Icons.delete,
          description: transactionName,
        ),
      );
    });
  }
}

Future checkToDeleteCloselyRelatedBalanceCorrectionTransaction(
  BuildContext context, {
  required Transaction transaction,
}) async {
  if (transaction.categoryFk == "0") {
    Transaction? closelyRelatedTransferCorrectionTransaction = await database
        .getCloselyRelatedBalanceCorrectionTransaction(transaction);
    if (closelyRelatedTransferCorrectionTransaction != null) {
      await openPopup(
        context,
        title: "delete-both-transfers-question".tr(),
        description: "delete-both-transfers-question-description".tr(),
        descriptionWidget: IgnorePointer(
          child: Column(
            children: [
              HorizontalBreak(
                  padding: EdgeInsetsDirectional.only(top: 15, bottom: 10)),
              TransactionEntry(
                useHorizontalPaddingConstrained: false,
                openPage: Container(),
                transaction: transaction,
                containerColor: Theme.of(context)
                    .colorScheme
                    .secondaryContainer
                    .withOpacity(0.4),
                customPadding: EdgeInsetsDirectional.zero,
              ),
              SizedBox(height: 5),
              TransactionEntry(
                useHorizontalPaddingConstrained: false,
                openPage: Container(),
                transaction: closelyRelatedTransferCorrectionTransaction,
                containerColor: Colors.transparent,
                customPadding: EdgeInsetsDirectional.zero,
              ),
            ],
          ),
        ),
        onCancel: () {
          popRoute(context);
        },
        onCancelLabel: "only-current".tr(),
        onSubmit: () async {
          openLoadingPopupTryCatch(() async {
            await database.deleteTransaction(
                closelyRelatedTransferCorrectionTransaction.transactionPk);
          });
          popRoute(context);
        },
        onSubmitLabel: "delete-both".tr(),
      );
    }
  }
}

Future deleteTransactionsPopup(
  BuildContext context, {
  required List<String> transactionPks,
  required RoutesToPopAfterDelete routesToPopAfterDelete,
}) async {
  DeletePopupAction? action = await openDeletePopup(
    context,
    title: "delete-selected-transactions".tr(),
    subtitle: transactionPks.length.toString() +
        " " +
        (transactionPks.length == 1
            ? "transaction".tr().toLowerCase()
            : "transactions".tr().toLowerCase()),
  );
  if (action == DeletePopupAction.Delete) {
    if (routesToPopAfterDelete == RoutesToPopAfterDelete.All) {
      popAllRoutes(context);
    } else if (routesToPopAfterDelete == RoutesToPopAfterDelete.One) {
      popRoute(context);
    }
    openLoadingPopupTryCatch(() async {
      await database.deleteTransactions(transactionPks);
      openSnackbar(
        SnackbarMessage(
          title: "deleted-transactions".tr(),
          icon: Icons.delete,
          description: transactionPks.length.toString() +
              " " +
              (transactionPks.length == 1
                  ? "transaction".tr().toLowerCase()
                  : "transactions".tr().toLowerCase()),
        ),
      );
    });
  }
  return action;
}
