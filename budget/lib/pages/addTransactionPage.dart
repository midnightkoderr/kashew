
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addBudgetPage.dart';
import 'package:budget/pages/addCategoryPage.dart';
import 'package:budget/pages/addObjectivePage.dart';
import 'package:budget/pages/addWalletPage.dart';
import 'package:budget/pages/editAssociatedTitlesPage.dart';
import 'package:budget/pages/editWalletsPage.dart';
import 'package:budget/pages/settingsPage.dart';
import 'package:budget/pages/transactionsListPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/navBarIconsData.dart';
import 'package:budget/struct/receipts.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/struct/upcomingTransactionsFunctions.dart';
import 'package:flutter/scheduler.dart';
import 'package:budget/struct/cardBillPayment.dart';
import 'package:budget/widgets/creditCard.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/categoryIcon.dart';
import 'package:budget/widgets/dropdownSelect.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/incomeExpenseTabSelector.dart';
import 'package:budget/widgets/navigationSidebar.dart';
import 'package:budget/widgets/selectedTransactionsAppBar.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:budget/widgets/sliverStickyLabelDivider.dart';
import 'package:budget/widgets/timeDigits.dart';
import 'package:budget/struct/initializeNotifications.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/radioItems.dart';
import 'package:budget/widgets/receiptPhotos.dart';
import 'package:budget/widgets/selectAmount.dart';
import 'package:budget/widgets/selectCategory.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textInput.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/selectChips.dart';
import 'package:budget/widgets/saveBottomButton.dart';
import 'package:budget/widgets/transactionEntry/transactionEntry.dart';
import 'package:budget/widgets/transactionEntry/transactionEntryTypeButton.dart';
import 'package:budget/widgets/transactionEntry/transactionLabel.dart';
import 'package:budget/widgets/util/contextMenu.dart';
import 'package:budget/widgets/util/showDatePicker.dart';
import 'package:budget/widgets/viewAllTransactionsButton.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'package:budget/colors.dart';
import 'package:flutter/services.dart' hide TextInput;
import 'package:provider/provider.dart';
import 'package:budget/widgets/util/showTimePicker.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:flutter/scheduler.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/iconButtonScaled.dart';
import 'package:budget/struct/linkHighlighter.dart';
import 'package:budget/widgets/listItem.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:budget/widgets/tappableTextEntry.dart';

part 'addTransactionInputs.dart';
part 'addTransactionSelectors.dart';
part 'transactionActions.dart';

//TODO
//only show the tags that correspond to selected category
//put recent used tags at the top? when no category selected

dynamic transactionTypeDisplayToEnum = {
  "Default": null,
  "Upcoming": TransactionSpecialType.upcoming,
  "Subscription": TransactionSpecialType.subscription,
  "Repetitive": TransactionSpecialType.repetitive,
  "Borrowed": TransactionSpecialType.debt,
  "Lent": TransactionSpecialType.credit,
  "Refund": TransactionSpecialType.refund,
  null: "Default",
  TransactionSpecialType.upcoming: "Upcoming",
  TransactionSpecialType.subscription: "Subscription",
  TransactionSpecialType.repetitive: "Repetitive",
  TransactionSpecialType.debt: "Borrowed",
  TransactionSpecialType.credit: "Lent",
  TransactionSpecialType.refund: "Refund",
};

class AddTransactionPage extends StatefulWidget {
  AddTransactionPage({
    Key? key,
    this.transaction,
    this.selectedBudget,
    this.selectedType,
    this.selectedObjective,
    this.selectedIncome,
    this.useCategorySelectedIncome = false,
    this.selectedAmount,
    this.selectedTitle,
    this.selectedCategory,
    this.selectedSubCategory,
    this.selectedWallet,
    this.selectedDate,
    this.selectedNotes,
    this.startInitialAddTransactionSequence = true,
    this.transferBalancePopup = false,
    required this.routesToPopAfterDelete,
    this.templatePk,
    this.onAdded,
  }) : super(key: key);

  //When a transaction is passed in, we are editing that transaction
  final Transaction? transaction;
  final Budget? selectedBudget;
  final TransactionSpecialType? selectedType;
  final Objective? selectedObjective;
  final RoutesToPopAfterDelete routesToPopAfterDelete;
  final bool? selectedIncome;
  final bool useCategorySelectedIncome;
  final double? selectedAmount;
  final String? selectedTitle;
  final TransactionCategory? selectedCategory;
  final TransactionCategory? selectedSubCategory;
  final TransactionWallet? selectedWallet;
  final DateTime? selectedDate;
  final String? selectedNotes;
  final bool startInitialAddTransactionSequence;
  final bool transferBalancePopup;
  final String? templatePk;
  // Called once the transaction was saved
  final VoidCallback? onAdded;

  @override
  _AddTransactionPageState createState() => _AddTransactionPageState();
}

class _AddTransactionPageState extends State<AddTransactionPage>
    with SingleTickerProviderStateMixin {
  TransactionCategory? selectedCategory;
  TransactionCategory? selectedSubCategory;
  double? selectedAmount;
  String? selectedAmountCalculation;
  String? selectedTitle;
  TransactionSpecialType? selectedType = null;
  DateTime selectedDate = DateTime.now();
  DateTime? selectedEndDate = null;
  int selectedPeriodLength = 1;
  String selectedRecurrence = "Monthly";
  String selectedRecurrenceDisplay = "month";
  BudgetReoccurence selectedRecurrenceEnum = BudgetReoccurence.monthly;
  bool selectedIncome = false;
  bool initiallySettingSelectedIncome = false;
  String? selectedPayer;
  String? selectedObjectivePk;
  String? selectedObjectiveLoanPk;
  String? selectedBudgetPk;
  Budget? selectedBudget;
  bool selectedPaid = true;
  bool selectedBudgetIsShared = false;
  String selectedWalletPk = appStateSettings["selectedWalletPk"];
  // With no starred account, a new transaction has no account until one is
  // picked. Until then selectedWalletPk is only used for the currency
  late bool walletIsChosen = widget.transaction != null ||
      widget.selectedWallet != null ||
      appStateSettings["noDefaultAccount"] != true;
  String? templatePk;
  bool notesInputFocused = false;
  // Photos for a transaction that isn't saved yet
  final List<String> waitingReceiptPhotos = [];
  bool showMoreOptions = false;
  List<String> selectedExcludedBudgetPks = [];
  late bool isAddedToLoanObjective =
      widget.selectedObjective?.type == ObjectiveType.loan ||
          widget.transaction?.objectiveLoanFk != null;
  // bool isSettingUpBalanceTransfer = false;

  String? textAddTransaction = "add-transaction".tr();

  Future<void> selectEndDate(BuildContext context) async {
    final DateTime? picked =
        await showCustomDatePicker(context, selectedEndDate ?? DateTime.now());
    if (picked != null) setSelectedEndDate(picked);
  }

  setSelectedEndDate(DateTime? date) {
    if (date != selectedEndDate) {
      setState(() {
        selectedEndDate = date;
      });
    }
  }

  void clearSelectedCategory() {
    setState(() {
      selectedCategory = null;
      selectedSubCategory = null;
    });
  }

  void setSelectedCategory(TransactionCategory category,
      {bool setIncome = true}) {
    if (isAddedToLoanObjective == false &&
        setIncome &&
        category.categoryPk != "0" &&
        selectedType != TransactionSpecialType.credit &&
        selectedType != TransactionSpecialType.debt &&
        selectedType != TransactionSpecialType.refund) {
      setSelectedIncome(category.income);
    }
    setState(() {
      if (selectedCategory != category) selectedSubCategory = null;
      selectedCategory = category;
    });
    return;
  }

  void setSelectedSubCategory(TransactionCategory? category, {toggle = false}) {
    setState(() {
      if (category == null) {
        selectedSubCategory = null;
      } else if (selectedSubCategory?.categoryPk == category.categoryPk &&
          toggle) {
        selectedSubCategory = null;
      } else {
        selectedSubCategory = category;
      }
    });
    return;
  }

  void setSelectedAmount(double amount, String amountCalculation) {
    if (amount == double.infinity ||
        amount == double.negativeInfinity ||
        amount.isNaN) {
      return;
    }
    if (amount == selectedAmount) {
      selectedAmountCalculation = amountCalculation;
    } else {
      setState(() {
        selectedAmount = amount;
        selectedAmountCalculation = amountCalculation;
      });
    }
    return;
  }

  void setSelectedTitle(String title, {bool setInput = true}) {
    if (setInput) setTextInput(_titleInputController, title);
    selectedTitle = title.trim();
    return;
  }

  void setSelectedTitleController(String title, {bool setInput = true}) {
    if (setInput) setTextInput(_titleInputController, title);
    selectedTitle = title;
    return;
  }

  void setSelectedNoteController(String note, {bool setInput = true}) {
    if (setInput) setTextInput(_noteInputController, note);
    return;
  }

  void setSelectedType(String type) {
    setState(() {
      selectedType = transactionTypeDisplayToEnum[type];
      if (selectedType == TransactionSpecialType.credit) {
        selectedIncome = false;
      } else if (selectedType == TransactionSpecialType.debt) {
        selectedIncome = true;
      } else if (selectedType == TransactionSpecialType.refund) {
        selectedIncome = true;
      }

      if (widget.transaction != null &&
          selectedType == null &&
          widget.transaction?.type == null &&
          widget.transaction?.paid == false) {
        selectedPaid = false;
      } else if (widget.transaction != null && selectedType != null) {
        selectedPaid = widget.transaction!.paid;
      } else if (selectedType == null) {
        selectedPaid = true;
      } else {
        selectedPaid = false;
      }

      if ((widget.transaction?.type != TransactionSpecialType.credit &&
              selectedType == TransactionSpecialType.credit) ||
          (widget.transaction?.type != TransactionSpecialType.debt &&
              selectedType == TransactionSpecialType.debt)) {
        selectedPaid = true;
      }
      if ((widget.transaction?.type != TransactionSpecialType.subscription &&
              selectedType == TransactionSpecialType.subscription) ||
          (widget.transaction?.type != TransactionSpecialType.repetitive &&
              selectedType == TransactionSpecialType.repetitive) ||
          (widget.transaction?.type != TransactionSpecialType.upcoming &&
              selectedType == TransactionSpecialType.upcoming)) {
        selectedPaid = false;
      }
      // A refund is applied to the account right away
      if (selectedType == TransactionSpecialType.refund) {
        selectedPaid = true;
      }
    });
    return;
  }

  // Switching to the Expense or Income tab turns a refund back into a normal transaction
  void setSelectedIncomeFromTab(bool value) {
    if (selectedType == TransactionSpecialType.refund) {
      setSelectedType("Default");
    }
    setSelectedIncome(value);
  }

  void setSelectedRefundTab() {
    setSelectedType("Refund");
  }

  void setSelectedPayer(String payer) {
    setState(() {
      selectedPayer = payer;
    });
    return;
  }

  void setSelectedBudgetPk(Budget? selectedBudgetPassed,
      {bool isSharedBudget = false}) {
    setState(() {
      selectedBudgetPk =
          selectedBudgetPassed == null ? null : selectedBudgetPassed.budgetPk;
      selectedBudget = selectedBudgetPassed;
      selectedBudgetIsShared = isSharedBudget;
      if (selectedBudgetPk != null && selectedPayer == null)
        selectedPayer = appStateSettings["currentUserEmail"] ?? "";
      if (isSharedBudget == false || selectedBudgetPassed?.sharedKey == null) {
        selectedPayer = null;
      }
    });
    return;
  }

  void setSelectedExcludedBudgetPks(List<String>? budgetPks) {
    setState(() {
      selectedExcludedBudgetPks = budgetPks ?? [];
    });
    return;
  }

  void setSelectedObjectivePk(String? selectedObjectivePkPassed) {
    setState(() {
      selectedObjectivePk = selectedObjectivePkPassed;
      setSelectedLoanObjectivePk(null);
    });
    return;
  }

  void setSelectedLoanObjectivePk(String? selectedLoanObjectivePkPassed) {
    setState(() {
      selectedObjectiveLoanPk = selectedLoanObjectivePkPassed;
      if (selectedLoanObjectivePkPassed == null) {
        isAddedToLoanObjective = false;
      } else {
        isAddedToLoanObjective = true;
        selectedObjectivePk = null;
        if (selectedType == TransactionSpecialType.credit ||
            selectedType == TransactionSpecialType.debt)
          setSelectedType("Default");
      }
    });
    return;
  }

  TransactionWallet? getSelectedWallet({required bool listen}) {
    return Provider.of<AllWallets>(context, listen: listen)
        .indexedByPk[selectedWalletPk];
  }

  void setSelectedIncome(bool value, {bool initiallySetting = false}) {
    setState(() {
      selectedIncome = value;
      initiallySettingSelectedIncome = initiallySetting;

      // Flip credit/debt selection if income/expense changed
      if (selectedType == TransactionSpecialType.credit &&
          selectedIncome == true) {
        setSelectedType("Borrowed");
      } else if (selectedType == TransactionSpecialType.debt &&
          selectedIncome == false) {
        setSelectedType("Lent");
      }
    });
  }

  void setSelectedWalletPk(String selectedWalletPkPassed) {
    setState(() {
      selectedWalletPk = selectedWalletPkPassed;
      walletIsChosen = true;
    });
  }

  // The account picker is hidden when there is only one account
  bool needsWalletSelection() {
    return walletIsChosen == false &&
        Provider.of<AllWallets>(context, listen: false).list.length > 1;
  }

  Future<Transaction> addDefaultMissingValues(Transaction transaction) async {
    bool getSelectedPaid = selectedPaid;
    try {
      if ((widget.transaction?.budgetFksExclude?.length ?? 0) > 0) {
        getSelectedPaid = (await database
                .getTransactionFromPk(widget.transaction!.transactionPk))
            .paid;
      }
    } catch (e) {}

    return transaction.copyWith(
      reoccurrence:
          Value(transaction.reoccurrence ?? BudgetReoccurence.monthly),
      periodLength: Value(transaction.periodLength ?? 1),
      paid: getSelectedPaid,
    );
  }

  bool lockAddTransaction = false;
  Future<bool> addTransaction() async {
    if (lockAddTransaction) return false;
    lockAddTransaction = true;

    bool result = await addTransactionLocked();
    //Wait for the UI frame to finish updating to allow smooth animation afterwards
    await SchedulerBinding.instance.endOfFrame;

    lockAddTransaction = false;
    savingHapticFeedback();
    return result;
  }

  Future<bool> addTransactionLocked() async {
    if (needsWalletSelection()) {
      TransactionWallet? wallet = await selectWalletPopup(
        context,
        allowEditWallet: true,
        allowDeleteWallet: false,
      );
      if (wallet == null) return false;
      setSelectedWalletPk(wallet.walletPk);
    }
    if (appStateSettings["canShowTransactionActionButtonTip"] == true &&
        selectedType != null &&
        selectedType != TransactionSpecialType.refund) {
      await openBottomSheet(
        context,
        fullSnap: true,
        PopupFramework(
          title: "transaction-type".tr(),
          child: Column(
            children: [
              SelectTransactionTypePopup(
                setTransactionType: (type) {},
                selectedTransactionType: null,
                onlyShowOneTransactionType: selectedType,
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(top: 12),
                child: Row(
                  children: [
                    Flexible(
                      child: Button(
                        color: Theme.of(context).colorScheme.tertiaryContainer,
                        textColor:
                            Theme.of(context).colorScheme.onTertiaryContainer,
                        label: "do-not-show-again".tr(),
                        onTap: () {
                          updateSettings(
                              "canShowTransactionActionButtonTip", false,
                              updateGlobalState: false);
                          popRoute(context);
                        },
                        expandedLayout: true,
                      ),
                    ),
                    SizedBox(width: 10),
                    Flexible(
                      child: Button(
                        label: "ok".tr(),
                        onTap: () {
                          popRoute(context);
                        },
                        expandedLayout: true,
                      ),
                    ),
                  ],
                ),
              )
            ],
          ),
        ),
      );
    }
    try {
      print("Added transaction");
      if (selectedTitle != null &&
          selectedCategory != null &&
          selectedTitle != "") {
        await addAssociatedTitles(
            selectedTitle!, selectedSubCategory ?? selectedCategory!);
      }

      Transaction createdTransaction = await createTransaction();

      if (widget.transaction != null) {
        // Only ask if changes were made that will affect other balance correction
        // set in the logic of updateCloselyRelatedBalanceTransfer

        // If these fields are touched they will not trigger the popup
        if ((await addDefaultMissingValues(widget.transaction!)).copyWith(
              dateTimeModified: Value(null),
              walletFk: "",
              name: "",
              note: "",
              income: false,
              amount: widget.transaction!.amount.abs(),
              objectiveFk: Value(null),
              objectiveLoanFk: Value(null),
            ) !=
            createdTransaction.copyWith(
              dateTimeModified: Value(null),
              walletFk: "",
              name: "",
              note: "",
              income: false,
              amount: createdTransaction.amount.abs(),
              objectiveFk: Value(null),
              objectiveLoanFk: Value(null),
            )) {
          Transaction? closelyRelatedTransferCorrectionTransaction =
              await database.getCloselyRelatedBalanceCorrectionTransaction(
                  widget.transaction!);

          if (closelyRelatedTransferCorrectionTransaction != null) {
            await openPopup(
              context,
              title: "update-both-transfers-question".tr(),
              description: "update-both-transfers-question-description".tr(),
              descriptionWidget: IgnorePointer(
                child: Column(
                  children: [
                    HorizontalBreak(
                        padding:
                            EdgeInsetsDirectional.only(top: 15, bottom: 10)),
                    TransactionEntry(
                      useHorizontalPaddingConstrained: false,
                      openPage: Container(),
                      transaction: createTransaction(),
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
                AllWallets allWallets =
                    Provider.of<AllWallets>(context, listen: false);
                await database.updateCloselyRelatedBalanceTransfer(
                  allWallets,
                  createdTransaction,
                  closelyRelatedTransferCorrectionTransaction,
                );
                popRoute(context);
              },
              onSubmitLabel: "update-both".tr(),
            );
          }
        }
      }

      final int? rowId = await database.createOrUpdateTransaction(
        insert: widget.transaction == null,
        createdTransaction,
        originalTransaction: widget.transaction,
      );

      if (rowId != null) {
        final Transaction transactionJustAdded =
            await database.getTransactionFromRowId(rowId);
        await saveWaitingReceiptPhotos(transactionJustAdded.transactionPk);

        // Do the flash animation only if the date was changed
        if (transactionJustAdded.dateCreated !=
            widget.transaction?.dateCreated) {
          flashTransaction(transactionJustAdded.transactionPk);

          // If a new transaction with an added date of 5 minutes of less before, flash only a bit
          if (widget.transaction == null &&
              transactionJustAdded.dateCreated.isAfter(
                DateTime.now().subtract(
                  Duration(minutes: 5),
                ),
              )) {
            flashTransaction(transactionJustAdded.transactionPk, flashCount: 2);
          } else {
            flashTransaction(transactionJustAdded.transactionPk);
          }
        }
      }

      if ([
        TransactionSpecialType.repetitive,
        TransactionSpecialType.subscription,
        TransactionSpecialType.upcoming
      ].contains(createdTransaction.type)) {
        setUpcomingNotifications(context);
      }

      if (createdTransaction.paid && createdTransaction.amount < 0) {
        await warnIfOverCreditLimit(
            Provider.of<AllWallets>(context, listen: false),
            createdTransaction.walletFk);
      }

      // recentlyAddedTransactionID.value =

      // Removed premium popup counter
      widget.onAdded?.call();
      return true;
    } catch (e) {
      if (e.toString() == "category-no-longer-exists") {
        openSnackbar(SnackbarMessage(
          title: "cannot-create-transaction".tr(),
          description: "category-no-longer-exists".tr(),
          icon: appStateSettings["outlinedIcons"]
              ? Icons.warning_amber_outlined
              : Icons.warning_amber_rounded,
        ));
        clearSelectedCategory();
      } else {
        openSnackbar(SnackbarMessage(
          title: "cannot-create-transaction".tr(),
          description: e.toString(),
          icon: appStateSettings["outlinedIcons"]
              ? Icons.warning_amber_outlined
              : Icons.warning_amber_rounded,
        ));
      }
      return false;
    }
  }

  // The transaction is saved by now, so a photo that fails must not undo that
  Future<void> saveWaitingReceiptPhotos(String transactionPk) async {
    if (waitingReceiptPhotos.isEmpty) return;
    for (String path in [...waitingReceiptPhotos]) {
      try {
        await saveReceiptPhoto(transactionPk, path);
        waitingReceiptPhotos.remove(path);
      } catch (e) {
        print("Could not save a receipt photo: " + e.toString());
        openSnackbar(SnackbarMessage(
          title: "receipt-photo-failed".tr(),
          icon: appStateSettings["outlinedIcons"]
              ? Icons.warning_outlined
              : Icons.warning_rounded,
        ));
      }
    }
    // The page can close, this goes on in the background
    syncReceiptsOrWarn();
  }

  Transaction createTransaction({bool removeShared = false}) {
    bool? createdAnotherFutureTransaction = widget.transaction != null
        ? widget.transaction!.createdAnotherFutureTransaction
        : null;
    bool paid = widget.transaction != null
        ? widget.transaction!.paid
        : selectedType == null || selectedType == TransactionSpecialType.refund;
    bool skipPaid = widget.transaction != null
        ? widget.transaction!.skipPaid
        : selectedType == null;

    if (selectedType != null &&
        widget.transaction != null &&
        widget.transaction!.type != selectedType) {
      createdAnotherFutureTransaction = false;

      if ([
        TransactionSpecialType.credit,
        TransactionSpecialType.debt,
        TransactionSpecialType.refund
      ].contains(selectedType)) {
        paid = true;
        skipPaid = false;
      } else {
        paid = false;
        skipPaid = false;
      }
    }

    Transaction createdTransaction = Transaction(
      transactionPk:
          widget.transaction != null ? widget.transaction!.transactionPk : "-1",
      pairedTransactionFk: widget.transaction?.pairedTransactionFk,
      name: (selectedTitle ?? "").trim(),
      amount: (selectedIncome || selectedAmount == 0 //Prevent negative 0
          ? (selectedAmount ?? 0).abs()
          : (selectedAmount ?? 0).abs() * -1),
      note: _noteInputController.text,
      categoryFk: selectedCategory?.categoryPk ?? "-1",
      subCategoryFk: selectedSubCategory?.categoryPk,
      dateCreated: selectedDate,
      endDate: selectedEndDate,
      dateTimeModified: null,
      income: selectedIncome,
      walletFk: selectedWalletPk,
      paid: selectedPaid,
      skipPaid: skipPaid,
      type: selectedType,
      reoccurrence: selectedRecurrenceEnum,
      periodLength: selectedPeriodLength <= 0 && selectedType != null
          ? 1
          : selectedPeriodLength,
      methodAdded:
          widget.transaction != null ? widget.transaction!.methodAdded : null,
      createdAnotherFutureTransaction: createdAnotherFutureTransaction,
      sharedKey: removeShared == false && widget.transaction != null
          ? widget.transaction!.sharedKey
          : null,
      sharedOldKey:
          widget.transaction != null ? widget.transaction!.sharedOldKey : null,
      transactionOwnerEmail: selectedPayer,
      transactionOriginalOwnerEmail:
          removeShared == false && widget.transaction != null
              ? widget.transaction!.transactionOriginalOwnerEmail
              : null,
      sharedStatus: removeShared == false && widget.transaction != null
          ? widget.transaction!.sharedStatus
          : null,
      sharedDateUpdated: removeShared == false && widget.transaction != null
          ? widget.transaction!.sharedDateUpdated
          : null,
      sharedReferenceBudgetPk: selectedBudgetPk,
      upcomingTransactionNotification: widget.transaction != null
          ? widget.transaction!.upcomingTransactionNotification
          : null,
      originalDateDue: widget.transaction != null
          ? widget.transaction!.originalDateDue
          : null,
      objectiveFk: selectedObjectivePk,
      objectiveLoanFk: selectedObjectiveLoanPk,
      budgetFksExclude:
          selectedExcludedBudgetPks.isEmpty ? null : selectedExcludedBudgetPks,
    );

    return createdTransaction;
  }

  Transaction? transactionInitial;

  // If a change was made, show the discard changes popup
  // When creating a new entry only
  void showDiscardChangesPopupIfNotEditing() {
    Transaction transactionCreated = createTransaction();
    if ((transactionCreated != transactionInitial ||
            waitingReceiptPhotos.isNotEmpty) &&
        widget.transaction == null) {
      discardChangesPopup(context, forceShow: true);
    } else {
      popRoute(context);
    }
  }

  late TextEditingController _titleInputController;
  late TextEditingController _noteInputController;
  late final Stream<List<Objective>> _loanObjectivesStream;

  @override
  void initState() {
    super.initState();
    _loanObjectivesStream =
        database.watchAllObjectives(objectiveType: ObjectiveType.loan);
    templatePk = widget.templatePk;
    if (widget.transaction != null) {
      //We are editing a transaction
      //Fill in the information from the passed in transaction
      _titleInputController =
          new TextEditingController(text: widget.transaction!.name);
      _noteInputController =
          new LinkHighlighter(initialText: widget.transaction!.note);
      selectedTitle = widget.transaction!.name;
      selectedDate = widget.transaction!.dateCreated;
      selectedEndDate = widget.transaction!.endDate;
      selectedWalletPk = widget.transaction!.walletFk;
      selectedAmount = widget.transaction!.amount.abs();
      selectedType = widget.transaction!.type;
      selectedPeriodLength = widget.transaction!.periodLength ?? 1;
      selectedRecurrenceEnum =
          widget.transaction!.reoccurrence ?? BudgetReoccurence.monthly;
      selectedRecurrence = enumRecurrence[selectedRecurrenceEnum];
      if (selectedPeriodLength == 1) {
        selectedRecurrenceDisplay = nameRecurrence[selectedRecurrence];
      } else {
        selectedRecurrenceDisplay = namesRecurrence[selectedRecurrence];
      }
      selectedPaid = widget.transaction!.paid;
      selectedIncome = widget.transaction!.income;
      selectedPayer = widget.transaction!.transactionOwnerEmail;
      selectedBudgetPk = widget.transaction!.sharedReferenceBudgetPk;
      selectedObjectivePk = widget.transaction!.objectiveFk;
      selectedObjectiveLoanPk = widget.transaction!.objectiveLoanFk;
      selectedExcludedBudgetPks = widget.transaction!.budgetFksExclude ?? [];
      // var amountString = widget.transaction!.amount.toStringAsFixed(2);
      // if (amountString.substring(amountString.length - 2) == "00") {
      //   selectedAmountCalculation =
      //       amountString.substring(0, amountString.length - 3);
      // } else {
      //   selectedAmountCalculation = amountString;
      // }
      textAddTransaction = "save-changes".tr();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        updateInitial();
      });
    } else {
      if (widget.selectedType != null) {
        setSelectedType(transactionTypeDisplayToEnum[widget.selectedType]);
      }

      _titleInputController = new TextEditingController();
      _noteInputController = new LinkHighlighter();

      Future.delayed(Duration(milliseconds: 0), () async {
        if (widget.transferBalancePopup) {
          openTransferBalancePopup();
          return;
        }
        if (widget.startInitialAddTransactionSequence == false) return;
        if (appStateSettings["askForTransactionTitle"]) {
          openBottomSheet(
            context,
            // Only allow full snap when entering a title
            popupWithKeyboard: true,
            SelectTitle(
              selectedTitle: selectedTitle,
              setSelectedNote: setSelectedNoteController,
              setSelectedTitle: setSelectedTitleController,
              setSelectedCategory: setSelectedCategory,
              setSelectedSubCategory: setSelectedSubCategory,
              next: () {
                afterSetTitle();
              },
              noteInputController: _noteInputController,
              setSelectedNoteController: setSelectedNoteController,
              setSelectedDateTime: (DateTime date) {
                setState(() {
                  selectedDate = date;
                });
              },
              selectedDate: widget.selectedDate,
            ),
          );
        } else {
          afterSetTitle();
        }
      });
    }
    if (widget.selectedBudget != null) {
      selectedBudget = widget.selectedBudget;
      selectedBudgetPk = widget.selectedBudget!.budgetPk;
      selectedPayer = appStateSettings["currentUserEmail"];
      selectedBudgetIsShared = widget.selectedBudget!.sharedKey != null;
    }
    if (widget.selectedObjective != null) {
      if (widget.selectedObjective?.type == ObjectiveType.loan) {
        selectedObjectiveLoanPk = widget.selectedObjective!.objectivePk;
      } else {
        selectedObjectivePk = widget.selectedObjective!.objectivePk;
      }
    }
    if (widget.selectedAmount != null) {
      selectedAmount = (widget.selectedAmount ?? 0).abs();
      // Removed the code that auto-sets selectedIncome, so selectedIncome keeps its default false or is determined by category or an explicit parameter
    }
    if (widget.selectedCategory != null) {
      selectedCategory = widget.selectedCategory;
      if (widget.useCategorySelectedIncome)
        selectedIncome = selectedCategory?.income ?? selectedIncome;
    }
    if (widget.selectedSubCategory != null) {
      selectedSubCategory = widget.selectedSubCategory;
    }
    if (widget.selectedTitle != null) {
      selectedTitle = widget.selectedTitle;
      Future.delayed(Duration.zero, () {
        setSelectedTitle(widget.selectedTitle ?? "");
      });
    }
    if (widget.selectedIncome != null) {
      selectedIncome = widget.selectedIncome!;
    }
    if (widget.selectedWallet != null) {
      selectedWalletPk = widget.selectedWallet!.walletPk;
    }
    if (widget.selectedDate != null) {
      selectedDate = widget.selectedDate!;
    }
    if (widget.selectedNotes != null) {
      setSelectedNoteController(widget.selectedNotes ?? "");
    }
    if (widget.transaction == null) {
      Future.delayed(Duration.zero, () {
        transactionInitial = createTransaction();
      });
    }

    setState(() {});
  }

  updateInitial() async {
    if (widget.transaction != null) {
      TransactionCategory? getSelectedCategory =
          await database.getCategoryInstance(widget.transaction!.categoryFk);

      TransactionCategory? getSelectedSubCategory =
          widget.transaction!.subCategoryFk == null
              ? null
              : await database.getCategoryInstanceOrNull(
                  widget.transaction!.subCategoryFk!);
      Budget? getBudget;
      try {
        getBudget = await database.getBudgetInstance(
            widget.transaction!.sharedReferenceBudgetPk ?? "-1");
      } catch (e) {}

      // Fix the default value when a transaction is opened but excluded from a budget
      bool getSelectedPaid = selectedPaid;
      try {
        if ((widget.transaction?.budgetFksExclude?.length ?? 0) > 0) {
          getSelectedPaid = (await database
                  .getTransactionFromPk(widget.transaction!.transactionPk))
              .paid;
        }
      } catch (e) {}

      setState(() {
        selectedPaid = getSelectedPaid;
        selectedCategory = getSelectedCategory;
        selectedSubCategory = getSelectedSubCategory;
        selectedBudget = getBudget;
        selectedBudgetIsShared =
            getBudget == null ? false : getBudget.sharedKey != null;
      });
    }
  }

  Future afterSetTitle() async {
    MainAndSubcategory mainAndSubcategory = await selectCategorySequence(
      context,
      selectedCategory: selectedCategory,
      setSelectedCategory: (TransactionCategory category) {
        setSelectedCategory(category,
            setIncome: initiallySettingSelectedIncome == false);
      },
      selectedSubCategory: selectedSubCategory,
      setSelectedSubCategory: setSelectedSubCategory,
      setSelectedIncome: (value) {
        setSelectedIncome(value == true, initiallySetting: value != null);
      },
      skipIfSet: true,
      selectedIncomeInitial:
          appStateSettings["showAllCategoriesWhenSelecting"] == true
              ? null
              : false,
      extraWidgetAfter: Column(
        children: [
          SelectAddedBudget(
            setSelectedBudget: setSelectedBudgetPk,
            selectedBudgetPk: selectedBudgetPk,
            extraHorizontalPadding: 13,
            wrapped: false,
          ),
          SelectObjective(
            setSelectedObjective: setSelectedObjectivePk,
            selectedObjectivePk: selectedObjectivePk,
            extraHorizontalPadding: 13,
            wrapped: false,
            objectiveType: ObjectiveType.goal,
          ),
        ],
      ),
    );

    if (mainAndSubcategory.main != null &&
        mainAndSubcategory.ignoredSubcategorySelection == false) {
      bool stayAfterAmount =
          appStateSettings["askForTransactionTitle"] == false &&
          appStateSettings["stayAfterSettingAmount"] == true;

      if (stayAfterAmount) {
        // The amount button shows "Set amount"; after setting, only close the dialog and stay on the add transaction page
        selectAmountPopup();
      } else {
        selectAmountPopup(
          next: () async {
            bool result = await addTransaction();
            // Keep everything open if it was not saved
            if (result == false) return;
            popRoute(context);
            popRoute(context);
          },
          nextLabel: textAddTransaction,
        );
      }
    }
  }

  selectAmountPopup({VoidCallback? next, String? nextLabel}) async {
    await openBottomSheet(
      context,
      fullSnap: true,
      PopupFramework(
        title: "enter-amount".tr(),
        hasPadding: false,
        underTitleSpace: false,
        child: SelectAmount(
          enableWalletPicker: true,
          selectedWalletPk: selectedWalletPk,
          walletIsChosen: needsWalletSelection() == false,
          setSelectedWalletPk: setSelectedWalletPk,
          padding: EdgeInsetsDirectional.symmetric(horizontal: 18),
          walletPkForCurrency: selectedWalletPk,
          // onlyShowCurrencyIcon:
          //     appStateSettings[
          //             "selectedWalletPk"] ==
          //         selectedWalletPk,
          onlyShowCurrencyIcon: true,
          amountPassed: (selectedAmount ?? "0").toString(),
          setSelectedAmount: setSelectedAmount,
          next: next ??
              () async {
                popRoute(context);
              },
          nextLabel: nextLabel ?? "set-amount".tr(),
        ),
      ),
    );
  }

  // void initializeBalanceTransfer() async {
  //   if (isSettingUpBalanceTransfer == false) {
  //     isSettingUpBalanceTransfer = true;
  //     TransactionCategory balanceCorrectionCategory =
  //         await initializeBalanceCorrectionCategory();
  //     setSelectedCategory(balanceCorrectionCategory);
  //     setSelectedWalletPk(appStateSettings["selectedWalletPk"]);
  //     setState(() {});
  //   }
  // }

  // void resetInitializeBalanceTransfer() {
  //   if (isSettingUpBalanceTransfer == true) {
  //     print("RESET");
  //     clearSelectedCategory();
  //     setState(() {
  //       isSettingUpBalanceTransfer = false;
  //     });
  //   }
  // }

  Future openTransferBalancePopup() async {
    bool? initialIsNegative;
    if (selectedObjectiveLoanPk != null) {
      initialIsNegative = selectedIncome;
    }
    dynamic result = await openBottomSheet(
      context,
      fullSnap: true,
      TransferBalancePopup(
        allowEditWallet: true,
        wallet: Provider.of<AllWallets>(context, listen: false)
            .indexedByPk[appStateSettings["selectedWalletPk"]]!,
        showAllEditDetails: true,
        initialAmount: selectedAmount,
        initialDate: selectedDate,
        initialTitle: selectedTitle,
        initialObjectiveLoanPk: selectedObjectiveLoanPk,
        initialIsNegative: initialIsNegative,
      ),
    );
    if (result == true) {
      popRoute(context);
    }
  }

  void openSelectSpecialTransactionTypeInfo() {
    openBottomSheet(
      context,
      fullSnap: false,
      PopupFramework(
        title: "select-transaction-type".tr(),
        child: SelectTransactionTypePopup(
          setTransactionType: (type) {
            setSelectedType(
              transactionTypeDisplayToEnum[type],
            );
          },
          selectedTransactionType: selectedType,
          transactionTypesToShow:
              getTransactionSpecialTypesToShowGivenInitialTypeWhenAddingTransaction(
            widget.selectedType,
            isAddedToLoanObjective,
          ),
        ),
      ),
    );
  }

  Widget _buildTitleAndNotes(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.start,
      children: [
        enableDoubleColumn(context)
            ? Container(height: 20)
            : Container(height: 10),
        TitleInput(
          clearWhenUnfocused: true,
          tryToCompleteSearch: true,
          setSelectedTitle: (title) {
            setSelectedTitle(title, setInput: false);
          },
          titleInputController: _titleInputController,
          setSelectedCategory: setSelectedCategory,
          setSelectedSubCategory: setSelectedSubCategory,
        ),
        Container(height: 14),
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 22),
          child: TransactionNotesTextInput(
            noteInputController: _noteInputController,
            setNotesInputFocused: (isFocused) {
              setState(() {
                notesInputFocused = isFocused;
              });
            },
            setSelectedNoteController: setSelectedNoteController,
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(
              start: 22, end: 22, top: 10),
          child: ReceiptPhotos(
            transactionPk: widget.transaction?.transactionPk,
            waitingPhotos: waitingReceiptPhotos,
          ),
        ),
      ],
    );
  }

  Widget _buildDetails(BuildContext context, Widget transactionTextInput) {
    return Flexible(
      child: Container(
        constraints: BoxConstraints(maxWidth: 900),
        child: FractionallySizedBox(
          widthFactor: enableDoubleColumn(context) == false ? 1 : 0.95,
          child: Column(
            children: [
              Container(height: 10),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
                child: AnimatedSwitcher(
                  duration: Duration(milliseconds: 300),
                  child: DateButton(
                    internalPadding: EdgeInsetsDirectional.only(
                        start: 12, bottom: 6, top: 6, end: 8),
                    key: ValueKey(selectedDate.toString()),
                    initialSelectedDate: selectedDate,
                    initialSelectedTime: TimeOfDay(
                        hour: selectedDate.hour, minute: selectedDate.minute),
                    setSelectedDate: (date) {
                      selectedDate = date;
                    },
                    setSelectedTime: (time) {
                      selectedDate = selectedDate.copyWith(
                          hour: time.hour, minute: time.minute);
                    },
                  ),
                ),
              ),
              enableDoubleColumn(context) == false
                  ? SizedBox(height: 5)
                  : SizedBox.shrink(),
              _buildTypeSelector(context),
              _buildRepeatOptions(context),
              // Wallet picker is in Select Amount... consider removing?
              _buildWalletSelector(context),
              SelectAddedBudget(
                selectedBudgetPk: selectedBudgetPk,
                setSelectedBudget: setSelectedBudgetPk,
                horizontalBreak: true,
              ),
              AnimatedExpanded(
                axis: Axis.vertical,
                expand: isAddedToLoanObjective == false,
                child: SelectObjective(
                  setSelectedObjective: setSelectedObjectivePk,
                  selectedObjectivePk: selectedObjectivePk,
                  horizontalBreak: true,
                  objectiveType: ObjectiveType.goal,
                ),
              ),
              SelectObjective(
                setSelectedObjective: setSelectedLoanObjectivePk,
                selectedObjectivePk: selectedObjectiveLoanPk,
                setSelectedIncome: setSelectedIncome,
                horizontalBreak: true,
                objectiveType: ObjectiveType.loan,
              ),
              AnimatedExpanded(
                expand:
                    selectedBudgetPk != null && selectedBudgetIsShared == true,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(top: 5),
                  child: SelectChips(
                    allowMultipleSelected: false,
                    wrapped: enableDoubleColumn(context),
                    items: <String>[...(selectedBudget?.sharedMembers ?? [])],
                    getLabel: (String item) {
                      return getMemberNickname(item);
                    },
                    onSelected: (String item) {
                      setSelectedPayer(item);
                    },
                    getSelected: (String item) {
                      return selectedPayer == item;
                    },

                  ),
                ),
              ),
              enableDoubleColumn(context)
                  ? SizedBox.shrink()
                  : transactionTextInput,
              SizedBox(height: 10),
              AnimatedExpanded(
                expand: showMoreOptions == false &&
                    selectedType == null &&
                    widget.transaction?.paid == false,
                child: Column(
                  children: [
                    HorizontalBreakAbove(
                      enabled: enableDoubleColumn(context),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: 22,
                          end: 22,
                          bottom: 8,
                          top: 5,
                        ),
                        child: SelectIncludeAmount(
                          selectedPaid: selectedPaid,
                          onSwitched: (value) {
                            setState(() {
                              selectedPaid = value;
                            });
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedExpanded(
                  expand: showMoreOptions == false &&
                      widget.transaction?.budgetFksExclude != null,
                  child: Column(
                    children: [
                      HorizontalBreakAbove(
                        enabled: enableDoubleColumn(context),
                        child: StickyLabelDivider(
                          info: "exclude-from-budget".tr(),
                        ),
                      ),
                      SelectExcludeBudget(
                        setSelectedExcludedBudgets:
                            setSelectedExcludedBudgetPks,
                        selectedExcludedBudgetPks: selectedExcludedBudgetPks,
                      ),
                    ],
                  )),
              // Refund an existing expense: opens a new refund
              // for the same account and category, so it nets
              // against that category's spending
              if (widget.transaction != null &&
                  widget.transaction!.income == false &&
                  widget.transaction!.categoryFk != "0" &&
                  widget.transaction!.objectiveLoanFk ==
                      null &&
                  widget.transaction!.type !=
                      TransactionSpecialType.credit &&
                  widget.transaction!.type !=
                      TransactionSpecialType.debt)
                _buildRefundButton(context),
              // A card bill that was saved as an expense counts what was
              // bought with the card twice
              if (widget.transaction != null &&
                  selectedType == null &&
                  canChangeToBillPayment(
                      Provider.of<AllWallets>(context), widget.transaction!))
                _buildChangeToBillPaymentButton(context),
              _buildMoreOptions(context),

              if (appStateSettings["showTransactionPk"] == true ||
                  appStateSettings["showMethodAdded"] == true)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                      start: 10, end: 10, top: 10),
                  child: Column(
                    children: [
                      if (widget.transaction?.methodAdded != null &&
                          appStateSettings["showMethodAdded"] == true)
                        TextFont(
                          text: "Added via: " +
                              (widget.transaction?.methodAdded?.name
                                      .toString()
                                      .capitalizeFirstofEach ??
                                  ""),
                          fontSize: 13,
                          textColor: getColor(context, "textLight"),
                          textAlign: TextAlign.center,
                          maxLines: 4,
                        ),
                      if (appStateSettings["showTransactionPk"] == true)
                        TextFont(
                          text: widget.transaction?.transactionPk ?? "",
                          fontSize: 13,
                          textColor: getColor(context, "textLight"),
                          textAlign: TextAlign.center,
                          maxLines: 4,
                        ),
                    ],
                  ),
                ),

              widget.transaction == null ||
                      widget.transaction!.sharedDateUpdated == null
                  ? SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 10, vertical: 28),
                      child: TextFont(
                        text: "synced".tr() +
                            " " +
                            getTimeAgo(
                              widget.transaction!.sharedDateUpdated!,
                            ).toLowerCase() +
                            "\n Created by " +
                            (widget.transaction!
                                    .transactionOriginalOwnerEmail ??
                                ""),
                        fontSize: 13,
                        textColor: getColor(context, "textLight"),
                        textAlign: TextAlign.center,
                        maxLines: 4,
                      ),
                    ),
              SizedBox(height: 80),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTypeSelector(BuildContext context) {
    return HorizontalBreakAbove(
      enabled: enableDoubleColumn(context),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(top: 5),
        child: SelectChips(
          allowMultipleSelected: false,
          wrapped: enableDoubleColumn(context),
          onLongPress: (item) {
            openSelectSpecialTransactionTypeInfo();
          },
          extraWidgetBefore: Transform.scale(
            scale: 1.3,
            child: IconButton(
              padding: EdgeInsetsDirectional.zero,
              visualDensity: VisualDensity.compact,
              icon: Icon(
                appStateSettings["outlinedIcons"]
                    ? Icons.info_outlined
                    : Icons.info_outline_rounded,
                size: 19,
              ),
              onPressed: openSelectSpecialTransactionTypeInfo,
            ),
          ),
          items:
              getTransactionSpecialTypesToShowGivenInitialTypeWhenAddingTransaction(
                  widget.selectedType, isAddedToLoanObjective),
          getLabel: (item) {
            if (item is TransactionSpecialType || item == null) {
              return transactionTypeDisplayToEnum[item]
                      ?.toString()
                      .toLowerCase()
                      .tr() ??
                  "";
            } else {
              return "installments".tr();
            }
          },
          onSelected: (item) async {
            if (item == "installments") {
              openPopup(
                context,
                title: "track-installments".tr(),
                description: "track-installments-description".tr(),
                icon: navBarIconsData["goals"]!.iconData,
                onSubmit: () async {
                  popRoute(context);
                  dynamic result = await startCreatingInstallment(
                      context: context);
                  if (result == true) popRoute(context);
                },
                onSubmitLabel: "ok".tr(),
                onCancel: () {
                  popRoute(context);
                },
                onCancelLabel: "cancel".tr(),
              );
            } else if (item is TransactionSpecialType ||
                item == null) {
              setSelectedType(transactionTypeDisplayToEnum[item]);
            }
          },
          getSelected: (item) {
            if (item is TransactionSpecialType || item == null) {
              return selectedType == item;
            } else {
              return false;
            }
          },
        ),
      ),
    );
  }

  Widget _buildRepeatOptions(BuildContext context) {
    return AnimatedExpanded(
      expand: selectedType == TransactionSpecialType.repetitive ||
          selectedType == TransactionSpecialType.subscription,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(bottom: 9),
        child: Column(
          children: [
            _buildRepeatLength(context),
            _buildRepeatEnd(context),
          ],
        ),
      ),
    );
  }

  Widget _buildRepeatLength(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 5),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          TextFont(
            text: "repeat-every".tr(),
            fontSize: 23,
            fontWeight: FontWeight.bold,
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TappableTextEntry(
                addTappableBackground: true,
                title: selectedPeriodLength.toString(),
                placeholder: "0",
                showPlaceHolderWhenTextEquals: "0",
                onTap: () {
                  selectPeriodLength(
                    context: context,
                    selectedPeriodLength:
                        selectedPeriodLength,
                    setSelectedPeriodLength: (period) =>
                        setSelectedPeriodLength(
                      period: period,
                      selectedRecurrence: selectedRecurrence,
                      setPeriodLength: (selectedPeriodLength,
                          selectedRecurrenceDisplay) {
                        this.selectedPeriodLength =
                            selectedPeriodLength;
                        this.selectedRecurrenceDisplay =
                            selectedRecurrenceDisplay;
                        setState(() {});
                      },
                    ),
                  );
                },
                fontSize: 23,
                fontWeight: FontWeight.bold,
                internalPadding:
                    EdgeInsetsDirectional.symmetric(
                        vertical: 4, horizontal: 6),
                padding: EdgeInsetsDirectional.symmetric(
                    vertical: 0, horizontal: 4),
              ),
              TappableTextEntry(
                addTappableBackground: true,
                title: selectedRecurrenceDisplay
                    .toString()
                    .toLowerCase()
                    .tr()
                    .toLowerCase(),
                placeholder: "",
                onTap: () {
                  selectRecurrence(
                    context: context,
                    selectedRecurrence: selectedRecurrence,
                    selectedPeriodLength:
                        selectedPeriodLength,
                    onChanged: (selectedRecurrence,
                        selectedRecurrenceEnum,
                        selectedRecurrenceDisplay) {
                      this.selectedRecurrence =
                          selectedRecurrence;
                      this.selectedRecurrenceEnum =
                          selectedRecurrenceEnum;
                      this.selectedRecurrenceDisplay =
                          selectedRecurrenceDisplay;
                      setState(() {});
                    },
                  );
                },
                fontSize: 23,
                fontWeight: FontWeight.bold,
                internalPadding:
                    EdgeInsetsDirectional.symmetric(
                        vertical: 4, horizontal: 6),
                padding: EdgeInsetsDirectional.symmetric(
                    vertical: 0, horizontal: 3),
              ),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildRepeatEnd(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedExpanded(
            expand: selectedEndDate != null,
            axis: Axis.horizontal,
            child: TextFont(
              text: "until".tr(),
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          Flexible(
            child: TappableTextEntry(
              title: (selectedEndDate == null
                  ? ""
                  : getWordedDateShort(
                      selectedEndDate!,
                      includeYear: selectedEndDate!.year !=
                          DateTime.now().year,
                    )),
              placeholder: selectedObjectiveLoanPk != null
                  ? "until-loan-reached".tr()
                  : selectedObjectivePk != null
                      ? "until-goal-reached".tr()
                      : "until-forever".tr(),
              showPlaceHolderWhenTextEquals: "",
              onTap: () {
                selectEndDate(context);
              },
              fontSize: 23,
              fontWeight: FontWeight.bold,
              internalPadding:
                  EdgeInsetsDirectional.symmetric(
                      vertical: 5, horizontal: 4),
              padding: EdgeInsetsDirectional.symmetric(
                  vertical: 0, horizontal: 5),
            ),
          ),
          Builder(builder: (context) {
            int? numberRepeats = widget.transaction
                        ?.createdAnotherFutureTransaction ==
                    true
                ? null
                : countTransactionOccurrences(
                    type: selectedType,
                    reoccurrence: selectedRecurrenceEnum,
                    periodLength: selectedPeriodLength,
                    dateCreated: selectedDate,
                    endDate: selectedEndDate,
                  );
            return AnimatedSizeSwitcher(
              child: numberRepeats != null
                  ? Padding(
                      padding: const EdgeInsetsDirectional
                          .symmetric(horizontal: 4),
                      child: TextFont(
                        key: ValueKey(1),
                        fontSize: 14.5,
                        textColor:
                            getColor(context, "textLight"),
                        text: "( ×" +
                            numberRepeats.toString() +
                            " )",
                      ),
                    )
                  : Container(
                      key: ValueKey(2),
                    ),
            );
          }),
          AnimatedSizeSwitcher(
            child: selectedEndDate != null
                ? Opacity(
                    key: ValueKey(1),
                    opacity: 0.5,
                    child: IconButtonScaled(
                      tooltip: "clear".tr(),
                      iconData: Icons.close_rounded,
                      iconSize: 16,
                      scale: 1.5,
                      onTap: () {
                        setSelectedEndDate(null);
                      },
                    ),
                  )
                : Container(
                    key: ValueKey(2),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildWalletSelector(BuildContext context) {
    return Provider.of<AllWallets>(context).list.length <= 1
        ? SizedBox.shrink()
        : HorizontalBreakAbove(
            enabled: enableDoubleColumn(context),
            child: Padding(
              padding: const EdgeInsetsDirectional.only(top: 5),
              child: SelectChips(
                wrapped: enableDoubleColumn(context),
                extraWidgetBeforeSticky: true,
                allowMultipleSelected: false,
                onLongPress: (TransactionWallet wallet) {
                  pushRoute(
                    context,
                    AddWalletPage(
                      wallet: wallet,
                      routesToPopAfterDelete:
                          RoutesToPopAfterDelete.PreventDelete,
                    ),
                  );
                },
                items: Provider.of<AllWallets>(context).list,
                getSelected: (TransactionWallet wallet) {
                  return walletIsChosen &&
                      getSelectedWallet(listen: false)?.walletPk ==
                          wallet.walletPk;
                },
                onSelected: (TransactionWallet wallet) {
                  setSelectedWalletPk(wallet.walletPk);
                },
                extraWidgetBefore: Provider.of<AllWallets>(context,
                                    listen: false)
                                .indexedByPk
                                .length >
                            3 &&
                        enableDoubleColumn(context) == false
                    ? SelectChipsAddButtonExtraWidget(
                        openPage: null,
                        onTap: () async {
                          dynamic result = await selectWalletPopup(
                            context,
                            selectedWallet: walletIsChosen
                                ? getSelectedWallet(listen: false)
                                : null,
                            allowEditWallet: true,
                            allowDeleteWallet: false,
                          );
                          if (result is TransactionWallet) {
                            setSelectedWalletPk(result.walletPk);
                          }
                        },
                        iconData: appStateSettings["outlinedIcons"]
                            ? Icons.expand_more_outlined
                            : Icons.expand_more_rounded,
                      )
                    : null,
                getCustomBorderColor: (TransactionWallet item) {
                  return dynamicPastel(
                    context,
                    lightenPastel(
                      HexColor(
                        item.colour,
                        defaultColor:
                            Theme.of(context).colorScheme.primary,
                      ),
                      amount: 0.3,
                    ),
                    amount: 0.4,
                  );
                },
                getLabel: (TransactionWallet wallet) {
                  return getWalletStringName(
                      Provider.of<AllWallets>(context), wallet);
                },
                extraWidgetAfter: SelectChipsAddButtonExtraWidget(
                  openPage: AddWalletPage(
                    routesToPopAfterDelete:
                        RoutesToPopAfterDelete.None,
                  ),
                ),
              ),
            ),
          );
  }

  Widget _buildRefundButton(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        start: 22,
        end: 22,
        bottom: 8,
        top: 5,
      ),
      child: Button(
        flexibleLayout: true,
        icon: appStateSettings["outlinedIcons"]
            ? Icons.undo_outlined
            : Icons.undo_rounded,
        label: "refund".tr(),
        onTap: () async {
          // Read everything before this page is popped
          double? refundAmount =
              selectedAmount?.abs();
          // Dated like the purchase so it nets in that month
          DateTime refundDate = selectedDate;
          String? refundTitle = selectedTitle;
          TransactionCategory? refundCategory =
              selectedCategory;
          TransactionCategory?
              refundSubCategory =
              selectedSubCategory;
          TransactionWallet? refundWallet =
              getSelectedWallet(listen: false);
          bool result = await addTransaction();
          if (result) {
            popRoute(context);
            pushRoute(
              null,
              AddTransactionPage(
                routesToPopAfterDelete:
                    RoutesToPopAfterDelete.One,
                selectedType:
                    TransactionSpecialType
                        .refund,
                selectedIncome: true,
                selectedAmount: refundAmount,
                selectedTitle: refundTitle,
                selectedCategory: refundCategory,
                selectedSubCategory:
                    refundSubCategory,
                selectedWallet: refundWallet,
                selectedDate: refundDate,
                startInitialAddTransactionSequence:
                    false,
              ),
            );
          }
        },
        color: Theme.of(context)
            .colorScheme
            .secondaryContainer,
        textColor: Theme.of(context)
            .colorScheme
            .onSecondaryContainer,
      ),
    );
  }

  Widget _buildChangeToBillPaymentButton(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        start: 22,
        end: 22,
        bottom: 8,
        top: 5,
      ),
      child: Button(
        flexibleLayout: true,
        icon: appStateSettings["outlinedIcons"]
            ? Icons.credit_score_outlined
            : Icons.credit_score_rounded,
        label: "change-to-bill-payment".tr(),
        onTap: () async {
          AllWallets allWallets =
              Provider.of<AllWallets>(context, listen: false);
          TransactionWallet? card =
              await askWhichCardWasPaid(context);
          if (card == null) return;
          // Keep what was changed on this page
          if (await addTransaction() == false) return;
          Transaction saved = await database.getTransactionFromPk(
              widget.transaction!.transactionPk);
          // The changes can make it something else, like an income
          if (canChangeToBillPayment(allWallets, saved)) {
            await changeToBillPayment(allWallets, saved, card);
          }
          popRoute(context);
        },
        color: Theme.of(context).colorScheme.secondaryContainer,
        textColor:
            Theme.of(context).colorScheme.onSecondaryContainer,
      ),
    );
  }

  Widget _buildMoreOptions(BuildContext context) {
    return AnimatedSizeSwitcher(
      child: showMoreOptions == false
          ? Padding(
              padding: const EdgeInsetsDirectional.only(top: 5),
              child: LowKeyButton(
                key: ValueKey(1),
                onTap: () {
                  setState(() {
                    showMoreOptions = true;
                  });
                },
                text: "more-options".tr(),
              ),
            )
          : Column(
              key: ValueKey(2),
              children: [
                HorizontalBreakAbove(
                  enabled: enableDoubleColumn(context) &&
                      (selectedType == null ||
                          widget.transaction != null),
                  child: Column(
                    children: [
                      if (selectedType == null)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: 22,
                            end: 22,
                            bottom: 8,
                            top: 5,
                          ),
                          child: SelectIncludeAmount(
                            selectedPaid: selectedPaid,
                            onSwitched: (value) {
                              setState(() {
                                selectedPaid = value;
                              });
                            },
                          ),
                        ),
                      if (widget.transaction != null)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: 22,
                            end: 22,
                            bottom: 8,
                            top: 5,
                          ),
                          child: Button(
                            flexibleLayout: true,
                            icon: appStateSettings["outlinedIcons"]
                                ? Icons.file_copy_outlined
                                : Icons.file_copy_rounded,
                            label: "duplicate".tr(),
                            onTap: () async {
                              bool result = await addTransaction();
                              // Not saved, so there is nothing to copy
                              if (result == false) return;
                              popRoute(context);
                              duplicateTransaction(context,
                                  widget.transaction!.transactionPk);
                            },
                            onLongPress: () async {
                              bool result = await addTransaction();
                              // Not saved, so there is nothing to copy
                              if (result == false) return;
                              popRoute(context);
                              duplicateTransaction(context,
                                  widget.transaction!.transactionPk,
                                  useCurrentDate: true);
                            },
                            color: Theme.of(context)
                                .colorScheme
                                .secondaryContainer,
                            textColor: Theme.of(context)
                                .colorScheme
                                .onSecondaryContainer,
                          ),
                        ),
                    ],
                  ),
                ),
                HorizontalBreakAbove(
                  enabled: enableDoubleColumn(context),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(top: 4),
                    child: StickyLabelDivider(
                      info: "exclude-from-budget".tr(),
                    ),
                  ),
                ),
                SelectExcludeBudget(
                  setSelectedExcludedBudgets:
                      setSelectedExcludedBudgetPks,
                  selectedExcludedBudgetPks:
                      selectedExcludedBudgetPks,
                ),
              ],
            ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    Color categoryColor,
    bool enableBalanceTransferTab,
    bool showRefundTab,
  ) {
    return AnimatedContainer(
      curve: Curves.easeInOut,
      duration: Duration(milliseconds: 300),
      color: categoryColor,
      child: Column(
        children: [
          _buildIncomeTabs(
            context,
            categoryColor,
            enableBalanceTransferTab,
            showRefundTab,
          ),
          _buildCategoryAndAmount(context),
          if (selectedCategory != null)
            SelectSubcategoryChips(
              setSelectedSubCategory: (category) {
                setSelectedSubCategory(category, toggle: true);
              },
              selectedCategoryPk: selectedCategory!.categoryPk,
              selectedSubCategoryPk: selectedSubCategory?.categoryPk,
              padding: const EdgeInsetsDirectional.only(bottom: 6),
            )
        ],
      ),
    );
  }

  Widget _buildIncomeTabs(
    BuildContext context,
    Color categoryColor,
    bool enableBalanceTransferTab,
    bool showRefundTab,
  ) {
    return GestureDetector(
      onLongPress: () async {
        if (enableBalanceTransferTab) {
          await openBottomSheet(
            context,
            PopupFramework(
              hasPadding: false,
              child: ShowTransactionsBalanceTransferTabSettingToggle(),
            ),
          );
          setState(() {});
        }
      },
      // Expense | Income | Refund | Transfer share one row that scrolls
      // horizontally when the tabs don't fit the screen width
      child: LayoutBuilder(builder: (context, constraints) {
        final bool transferVisible =
            appStateSettings["showTransactionsBalanceTransferTab"] ==
                    true &&
                enableBalanceTransferTab;
        final int tabCount = showRefundTab ? 3 : 2;
        final double minContentWidth =
            (tabCount + (transferVisible ? 1 : 0)) * 110.0;
        final double contentWidth = constraints.maxWidth > minContentWidth
            ? constraints.maxWidth
            : minContentWidth;
        return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
        width: contentWidth,
        child: IntrinsicHeight(
        child: Row(
          children: [
            Flexible(
              flex: tabCount,
              child: StreamBuilder<List<Objective>>(stream: _loanObjectivesStream, builder: (context, snapshot) {
                String incomeLabel = "collected".tr();
                String expenseLabel = "paid".tr();
                
                if (snapshot.hasData && isAddedToLoanObjective && selectedObjectiveLoanPk != null) {
                  // Find the loan objective
                  Objective? loanObjective;
                  try {
                    loanObjective = snapshot.data!.firstWhere((obj) => obj.objectivePk == selectedObjectiveLoanPk);
                  } catch (e) {
                    // If not found, use default
                  }
                  
                  if (loanObjective != null) {
                    bool isDifferenceMode = loanObjective.amount == -1 && appStateSettings["longTermLoansDifferenceFeature"] == true;
                    
                    // Received status (incomeLabel)
                    if (isDifferenceMode) {
                      incomeLabel = "borrowed".tr();
                    } else if (loanObjective.income == false) {
                      // Lent
                      incomeLabel = "collected".tr();
                    } else {
                      // Borrowed
                      incomeLabel = "borrowed".tr();
                    }
                    
                    // Paid status (expenseLabel)
                    if (isDifferenceMode) {
                      expenseLabel = "lent".tr();
                    } else if (loanObjective.income == false) {
                      // Lent
                      expenseLabel = "lent".tr();
                    } else {
                      // Borrowed
                      expenseLabel = "paid".tr();
                    }
                  }
                }
                
                return IncomeExpenseTabSelector(
                  // The tab controller length depends on this, so rebuild when it changes
                  key: ValueKey(showRefundTab),
                  hasBorderRadius: false,
                  onTabChanged: setSelectedIncomeFromTab,
                  initialTabIsIncome: selectedIncome,
                  showRefundTab: showRefundTab,
                  initialTabIsRefund:
                      selectedType == TransactionSpecialType.refund,
                  onRefundTabSelected: setSelectedRefundTab,
                  syncWithInitial: true,
                  color: categoryColor,
                  unselectedColor: Colors.black.withOpacity(0.2),
                  unselectedLabelColor: Colors.white.withOpacity(0.3),
                  incomeLabel: isAddedToLoanObjective
                      ? incomeLabel
                      : selectedType == TransactionSpecialType.debt ||
                              selectedType == TransactionSpecialType.credit
                          ? "borrowed".tr()
                          : selectedCategory?.categoryPk == "0"
                              ? "transfer-in".tr()
                              : null,
                  incomeIconColor: isAddedToLoanObjective ||
                          selectedType == TransactionSpecialType.debt ||
                          selectedType == TransactionSpecialType.credit
                      ? getColor(context, "unPaidOverdue")
                      : null,
                  expenseLabel: isAddedToLoanObjective
                      ? expenseLabel
                      : selectedType == TransactionSpecialType.debt ||
                              selectedType == TransactionSpecialType.credit
                          ? "lent".tr()
                          : selectedCategory?.categoryPk == "0"
                              ? "transfer-out".tr()
                              : null,
                  expenseIconColor: isAddedToLoanObjective ||
                          selectedType == TransactionSpecialType.debt ||
                          selectedType == TransactionSpecialType.credit
                      ? getColor(context, "unPaidUpcoming")
                    : null,
                );
              }),
            ),
            if (appStateSettings["showTransactionsBalanceTransferTab"] ==
                    true &&
                enableBalanceTransferTab)
              Flexible(
                flex: 1,
                child: Column(
                  children: [
                    Expanded(
                      child: Tappable(
                        color: Colors.black.withOpacity(0.2),
                        onTap: () async {
                          openTransferBalancePopup();
                        },
                        child: ExpenseIncomeSelectorLabel(
                          selectedIncome: false,
                          showIcons: false,
                          label: "transfer".tr(),
                          isIncome: true,
                          customIcon: Icon(
                            appStateSettings["outlinedIcons"]
                                ? Icons.compare_arrows_outlined
                                : Icons.compare_arrows_rounded,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        ),
        ),
        );
      }),
    );
  }

  Widget _buildCategoryAndAmount(BuildContext context) {
    return Row(
      children: [
        Tappable(
          onLongPress: () async {
            await pushRoute(
              context,
              AddCategoryPage(
                category: selectedCategory,
                routesToPopAfterDelete: RoutesToPopAfterDelete.One,
              ),
            );
            if (selectedCategory != null) {
              TransactionCategory category = await database
                  .getCategory(selectedCategory!.categoryPk)
                  .$2;
              setSelectedCategory(category,
                  setIncome: selectedCategory?.income != category.income);
            }
          },
          onTap: () async {
            //resetInitializeBalanceTransfer();
            await selectCategorySequence(
              context,
              selectedCategory: selectedCategory,
              setSelectedCategory: setSelectedCategory,
              selectedSubCategory: selectedSubCategory,
              setSelectedSubCategory: setSelectedSubCategory,
              skipIfSet: false,
              // A refund goes in an expense category
              selectedIncomeInitial:
                  selectedType == TransactionSpecialType.refund
                      ? false
                      : selectedIncome,
            );
          },
          color: Colors.transparent,
          child: Container(
            height: 136,
            padding: const EdgeInsetsDirectional.only(start: 17, end: 20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedSwitcher(
                  duration: Duration(milliseconds: 300),
                  child: CategoryIcon(
                    tintEnabled: false,
                    canEditByLongPress: false,
                    noBackground: true,
                    key: ValueKey(selectedCategory?.categoryPk ?? ""),
                    category: selectedCategory,
                    size: 60,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: CustomContextMenu(
            buttonItems: [
              ContextMenuButtonItem(
                type: ContextMenuButtonType.copy,
                onPressed: () {
                  ContextMenuController.removeAny();
                  copyToClipboard(
                    convertToMoney(
                      alwaysShow: true,
                      Provider.of<AllWallets>(context, listen: false),
                      currencyKey:
                          Provider.of<AllWallets>(context, listen: false)
                              .indexedByPk[selectedWalletPk]
                              ?.currency,
                      selectedAmount ?? 0,
                      finalNumber: selectedAmount ?? 0,
                      decimals:
                          getSelectedWallet(listen: false)?.decimals,
                    ),
                  );
                },
              ),
              ContextMenuButtonItem(
                type: ContextMenuButtonType.paste,
                onPressed: () async {
                  ContextMenuController.removeAny();
                  double? amount = await readAmountFromClipboard();
                  if (amount != null) {
                    setSelectedAmount(amount, amount.toString());
                  }
                },
              ),
            ],
            tappableBuilder: (onLongPress) {
              return Tappable(
                color: Colors.transparent,
                onLongPress: onLongPress,
                onTap: selectAmountPopup,
                child: Container(
                  padding: const EdgeInsetsDirectional.only(end: 37),
                  height: 136,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(height: 5),
                      AnimatedSwitcher(
                        duration: Duration(milliseconds: 350),
                        child: Align(
                          key: ValueKey(selectedWalletPk.toString() +
                              selectedAmount.toString()),
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextFont(
                            textAlign: TextAlign.end,
                            text: convertToMoney(
                              alwaysShow: true,
                              Provider.of<AllWallets>(context),
                              selectedAmount ?? 0,
                              decimals: getSelectedWallet(listen: true)
                                  ?.decimals,
                              currencyKey: getSelectedWallet(listen: true)
                                  ?.currency,
                              addCurrencyName:
                                  ((getSelectedWallet(listen: true)
                                          ?.currency) !=
                                      Provider.of<AllWallets>(context)
                                          .indexedByPk[appStateSettings[
                                              "selectedWalletPk"]]
                                          ?.currency),
                            ),
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            maxLines: 1,
                            autoSizeText: true,
                          ),
                        ),
                      ),
                      Provider.of<AllWallets>(context).list.length <= 1 ||
                              selectedWalletPk ==
                                  appStateSettings["selectedWalletPk"] ||
                              ((getSelectedWallet(listen: true)
                                      ?.currency) ==
                                  Provider.of<AllWallets>(context)
                                      .indexedByPk[appStateSettings[
                                          "selectedWalletPk"]]
                                      ?.currency)
                          ? AnimatedSizeSwitcher(
                              switcherDuration:
                                  Duration(milliseconds: 350),
                              child: Container(
                                key: ValueKey(
                                    selectedCategory?.name ?? ""),
                                width: double.infinity,
                                child: TextFont(
                                  textAlign: TextAlign.end,
                                  fontSize: 18,
                                  text: selectedCategory?.name ?? "",
                                  maxLines: 2,
                                ),
                              ),
                            )
                          : AnimatedSwitcher(
                              duration: Duration(milliseconds: 350),
                              child: Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: TextFont(
                                  textAlign: TextAlign.end,
                                  text: convertToMoney(
                                    alwaysShow: true,
                                    Provider.of<AllWallets>(context),
                                    (selectedAmount ?? 0) *
                                        (amountRatioToPrimaryCurrencyGivenPk(
                                            Provider.of<AllWallets>(
                                                context),
                                            selectedWalletPk)),
                                  ),
                                  fontSize: 18,
                                  maxLines: 1,
                                  autoSizeText: true,
                                ),
                              ),
                            ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSaveButtons(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.bottomCenter,
      child: AddGradientOnTop(
        child: Row(
          children: [
            Expanded(
              child: selectedCategory == null
                  ? Button(
                      hasBottomExtraSafeArea: true,
                      label: "select-category".tr(),
                      onTap: () {
                        selectCategorySequence(
                          context,
                          selectedCategory: selectedCategory,
                          setSelectedCategory: setSelectedCategory,
                          selectedSubCategory: selectedSubCategory,
                          setSelectedSubCategory: setSelectedSubCategory,
                          skipIfSet: false,
                          // A refund goes in an expense category
                          selectedIncomeInitial:
                              selectedType == TransactionSpecialType.refund
                                  ? false
                                  : selectedIncome,
                        );
                      },
                    )
                  : selectedAmount == null
                      ? Button(
                          hasBottomExtraSafeArea: true,
                          label: "enter-amount".tr(),
                          onTap: () {
                            selectAmountPopup();
                          },
                        )
                      : Button(
                          hasBottomExtraSafeArea: true,
                          label: widget.transaction != null
                              ? "save-changes".tr()
                              : textAddTransaction ?? "",
                          onTap: () async {
                            bool result = await addTransaction();
                            if (result) popRoute(context);
                          },
                        ),
            ),
            AnimatedSizeSwitcher(
              clipBehavior: Clip.none,
              child: widget.transaction != null &&
                      selectedType != null &&
                      selectedType != TransactionSpecialType.refund
                  ? Container(
                      key: ValueKey(1),
                      padding: EdgeInsetsDirectional.only(start: 5),
                      child: Button(
                        hasBottomExtraSafeArea: true,
                        color: isTransactionActionDealtWith(
                                createTransaction())
                            ? Theme.of(context)
                                .colorScheme
                                .tertiaryContainer
                            : null,
                        textColor: isTransactionActionDealtWith(
                                createTransaction())
                            ? Theme.of(context)
                                .colorScheme
                                .onTertiaryContainer
                            : null,
                        label: widget.transaction != null
                            ? getTransactionActionNameFromType(
                                    createTransaction())
                                .tr()
                            : "",
                        onTap: () async {
                          if (widget.transaction != null &&
                              selectedType != null) {
                            await openTransactionActionFromType(
                              context,
                              createTransaction(),
                              runBefore: () async {
                                await addTransaction();
                                popRoute(context);
                              },
                            );
                          }
                        },
                      ),
                    )
                  : Container(
                      key: ValueKey(2),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Color categoryColor = dynamicPastel(
      context,
      HexColor(
        selectedCategory?.colour,
        defaultColor: dynamicPastel(
          context,
          Theme.of(context).colorScheme.primary,
          amount: appStateSettings["materialYou"] ? 0.55 : 0.2,
        ),
      ),
      amount: 0.35,
    );

    Widget transactionTextInput = _buildTitleAndNotes(context);

    Widget transactionDetailsParameters = _buildDetails(
      context,
      transactionTextInput,
    );

    bool enableBalanceTransferTab = widget.transaction == null &&
        Provider.of<AllWallets>(context).indexedByPk.keys.length > 1;

    // Only offer Refund for plain transactions
    bool showRefundTab = isAddedToLoanObjective == false &&
        selectedCategory?.categoryPk != "0" &&
        (selectedType == null || selectedType == TransactionSpecialType.refund);

    Widget transactionAmountAndCategoryHeader = _buildHeader(
      context,
      categoryColor,
      enableBalanceTransferTab,
      showRefundTab,
    );

    return WillPopScope(
      onWillPop: () async {
        if (widget.transaction != null) {
          discardChangesPopup(
            context,
            previousObject: await addDefaultMissingValues(widget.transaction!),
            currentObject: await createTransaction(),
          );
        } else {
          showDiscardChangesPopupIfNotEditing();
        }
        return false;
      },
      child: PageFramework(
        belowAppBarPaddingWhenCenteredTitleSmall: 0,
        resizeToAvoidBottomInset: true,
        title: widget.transaction == null
            ? isAddedToLoanObjective
                ? "add-record".tr()
                : "add-transaction".tr()
            : isAddedToLoanObjective
                ? "edit-record".tr()
                : "edit-transaction".tr(),
        dragDownToDismiss: true,
        onBackButton: () async {
          if (widget.transaction != null) {
            discardChangesPopup(
              context,
              previousObject:
                  await addDefaultMissingValues(widget.transaction!),
              currentObject: await createTransaction(),
            );
          } else {
            showDiscardChangesPopupIfNotEditing();
          }
        },
        onDragDownToDismiss: () async {
          if (widget.transaction != null) {
            discardChangesPopup(
              context,
              previousObject:
                  await addDefaultMissingValues(widget.transaction!),
              currentObject: await createTransaction(),
            );
          } else {
            showDiscardChangesPopupIfNotEditing();
          }
        },
        actions: [
          widget.transaction != null
              ? IconButton(
                  padding: EdgeInsetsDirectional.all(15),
                  tooltip: "delete-transaction".tr(),
                  onPressed: () async {
                    deleteTransactionPopup(
                      context,
                      transaction: widget.transaction!,
                      category: selectedCategory,
                      routesToPopAfterDelete: widget.routesToPopAfterDelete,
                    );
                  },
                  icon: Icon(appStateSettings["outlinedIcons"]
                      ? Icons.delete_outlined
                      : Icons.delete_rounded),
                )
              : SizedBox.shrink()
        ],
        overlay: MinimizeKeyboardFABOverlay(isEnabled: notesInputFocused),
        staticOverlay: _buildSaveButtons(context),
        listWidgets: [
          enableDoubleColumn(context) == false
              ? transactionAmountAndCategoryHeader
              : SizedBox.shrink(),
          enableDoubleColumn(context)
              ? SizedBox(height: 50)
              : SizedBox.shrink(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              enableDoubleColumn(context) == false
                  ? SizedBox.shrink()
                  : Flexible(
                      child: Container(
                        constraints: BoxConstraints(maxWidth: 900),
                        padding: const EdgeInsets.only(bottom: 80),
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: 13),
                              child: ClipRRect(
                                child: transactionAmountAndCategoryHeader,
                                borderRadius:
                                    BorderRadiusDirectional.circular(15),
                              ),
                            ),
                            transactionTextInput,
                          ],
                        ),
                      ),
                    ),
              transactionDetailsParameters,
            ],
          ),
        ],
      ),
    );
  }
}
