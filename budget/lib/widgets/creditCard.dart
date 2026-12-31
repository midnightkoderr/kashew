import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addWalletPage.dart';
import 'package:budget/pages/editWalletsPage.dart';
import 'package:budget/struct/creditCards.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openContainerNavigation.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/selectAmount.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

String _cardMoney(
    AllWallets allWallets, TransactionWallet card, double amount) {
  return convertToMoney(
    allWallets,
    amount,
    currencyKey: card.currency,
    decimals: card.decimals,
    addCurrencyName: allWallets.allContainSameCurrency() == false,
  );
}

// "You owe ₹1,000", or "₹200 in credit" after paying too much
String getCardBalanceText(
    AllWallets allWallets, TransactionWallet card, double balance) {
  double inCredit = CreditCards.inCredit(balance, card.decimals);
  if (inCredit > 0) {
    return "amount-in-credit"
        .tr()
        .replaceAll("{}", _cardMoney(allWallets, card, inCredit));
  }
  return "you-owe-amount".tr().replaceAll("{}",
      _cardMoney(allWallets, card, CreditCards.owed(balance, card.decimals)));
}

// "₹49,000 available", or null when the card has no limit
String? getCardAvailableText(
    AllWallets allWallets, TransactionWallet card, double balance) {
  double? available =
      CreditCards.available(balance, card.creditLimit, card.decimals);
  if (available == null) return null;
  return "amount-available"
      .tr()
      .replaceAll("{}", _cardMoney(allWallets, card, available));
}

// Shown on the page of a credit card instead of the account total
class CreditCardSummary extends StatelessWidget {
  const CreditCardSummary({
    required this.card,
    required this.openPage,
    super.key,
  });
  final TransactionWallet card;
  final Widget openPage;

  @override
  Widget build(BuildContext context) {
    AllWallets allWallets = Provider.of<AllWallets>(context);
    return StreamBuilder<double?>(
      stream: database.watchTotalOfWalletNoConversion(card.walletPk),
      builder: (context, snapshot) {
        double balance = snapshot.data ?? 0;
        String? available = getCardAvailableText(allWallets, card, balance);
        double overLimit =
            CreditCards.overLimit(balance, card.creditLimit, card.decimals);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: BoxDecoration(
                  boxShadow: boxShadowCheck(boxShadowGeneral(context))),
              child: OpenContainerNavigation(
                closedColor: getColor(context, "lightDarkAccentHeavyLight"),
                openPage: openPage,
                borderRadius: 15,
                button: (openContainer) {
                  return Tappable(
                    color: getColor(context, "lightDarkAccentHeavyLight"),
                    onTap: () => openContainer(),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 15, vertical: 17),
                      child: Column(
                        children: [
                          TextFont(
                            text: getCardBalanceText(allWallets, card, balance),
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                          ),
                          if (available != null)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(top: 6),
                              child: TextFont(
                                text: available +
                                    " · " +
                                    "credit-limit".tr() +
                                    ": " +
                                    _cardMoney(
                                        allWallets, card, card.creditLimit!),
                                fontSize: 14,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                textColor: getColor(context, "textLight"),
                              ),
                            ),
                          if (overLimit > 0)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(top: 6),
                              child: TextFont(
                                text: "amount-over-limit".tr().replaceAll("{}",
                                    _cardMoney(allWallets, card, overLimit)),
                                fontSize: 14,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                textColor: getColor(context, "expenseAmount"),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            SizedBox(height: 10),
            Button(
              label: "pay-bill".tr(),
              icon: appStateSettings["outlinedIcons"]
                  ? Icons.credit_score_outlined
                  : Icons.credit_score_rounded,
              expandedLayout: true,
              // Wait for the balance, it is filled in as the amount
              disabled: snapshot.connectionState == ConnectionState.waiting,
              onTap: () {
                openBottomSheet(
                  context,
                  fullSnap: true,
                  TransferBalancePopup(
                    wallet: null,
                    allowEditWallet: false,
                    payCard: card,
                    initialAmount: CreditCards.owed(balance, card.decimals),
                    initialTitle:
                        "card-bill-payment".tr().replaceAll("{}", card.name),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

// "You owe ₹5" and "₹195 available", on the page where a card is edited
class CreditCardBalanceRow extends StatelessWidget {
  const CreditCardBalanceRow({required this.card, super.key});
  // With the limit as it is entered, also when it is not saved yet
  final TransactionWallet card;

  @override
  Widget build(BuildContext context) {
    AllWallets allWallets = Provider.of<AllWallets>(context);
    return StreamBuilder<double?>(
      stream: database.watchTotalOfWalletNoConversion(card.walletPk),
      builder: (context, snapshot) {
        double balance = snapshot.data ?? 0;
        double overLimit =
            CreditCards.overLimit(balance, card.creditLimit, card.decimals);
        return SettingsContainer(
          title: getCardBalanceText(allWallets, card, balance),
          description: overLimit > 0
              ? "amount-over-limit"
                  .tr()
                  .replaceAll("{}", _cardMoney(allWallets, card, overLimit))
              : getCardAvailableText(allWallets, card, balance),
          icon: appStateSettings["outlinedIcons"]
              ? Icons.account_balance_wallet_outlined
              : Icons.account_balance_wallet_rounded,
        );
      },
    );
  }
}

// Asks what is owed on an account with money that is changed to a credit card.
// Closes with the amount, or with null when the balance has to stay as it is
class CardOwedPopup extends StatefulWidget {
  const CardOwedPopup({required this.card, required this.balance, super.key});
  final TransactionWallet card;
  final double balance;

  @override
  State<CardOwedPopup> createState() => _CardOwedPopupState();
}

class _CardOwedPopupState extends State<CardOwedPopup> {
  double owed = 0;

  @override
  Widget build(BuildContext context) {
    return PopupFramework(
      title: "how-much-owed-on-card".tr(),
      subtitle: "how-much-owed-on-card-description".tr().replaceAll(
          "{}",
          _cardMoney(
              Provider.of<AllWallets>(context), widget.card, widget.balance)),
      hasPadding: false,
      underTitleSpace: false,
      child: SelectAmount(
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 18),
        onlyShowCurrencyIcon: true,
        selectedWalletPk: widget.card.walletPk,
        amountPassed: "0",
        setSelectedAmount: (amount, _) => owed = amount.abs(),
        next: () => popRoute(context, owed),
        currencyKey: widget.card.currency,
        nextLabel: "set-amount".tr(),
        allowZero: true,
        decimals: widget.card.decimals == 2 ? null : widget.card.decimals,
      ),
    );
  }
}

// The purchase is already made, so this only warns
Future<void> warnIfOverCreditLimit(
    AllWallets allWallets, String walletPk) async {
  TransactionWallet? card = allWallets.indexedByPk[walletPk];
  if (card == null || card.isCredit == false || card.creditLimit == null)
    return;
  double balance =
      await database.watchTotalOfWalletNoConversion(walletPk).first ?? 0;
  double overLimit =
      CreditCards.overLimit(balance, card.creditLimit, card.decimals);
  if (overLimit <= 0) return;
  openSnackbar(
    SnackbarMessage(
      title: "over-credit-limit".tr(),
      description: card.name +
          ": " +
          "amount-over-limit"
              .tr()
              .replaceAll("{}", _cardMoney(allWallets, card, overLimit)),
      icon: appStateSettings["outlinedIcons"]
          ? Icons.warning_outlined
          : Icons.warning_rounded,
    ),
  );
}

// An expense that can turn out to be the payment of a card's bill
bool canChangeToBillPayment(AllWallets allWallets, Transaction transaction) {
  return transaction.type == null &&
      transaction.paid &&
      transaction.income == false &&
      transaction.categoryFk != "0" &&
      transaction.objectiveLoanFk == null &&
      transaction.sharedKey == null &&
      allWallets.indexedByPk[transaction.walletFk]?.isCredit != true &&
      allWallets.list.any((wallet) => wallet.isCredit);
}

// Asks which card was paid. Returns null when the user changed their mind
Future<TransactionWallet?> askWhichCardWasPaid(BuildContext context) async {
  AllWallets allWallets = Provider.of<AllWallets>(context, listen: false);
  TransactionWallet? card = await selectWalletPopup(
    context,
    title: "which-card-was-paid".tr(),
    allowEditWallet: false,
    removeWalletPks: allWallets.list
        .where((wallet) => wallet.isCredit == false)
        .map((wallet) => wallet.walletPk)
        .toList(),
  );
  if (card == null) return null;
  dynamic result = await openPopup(
    context,
    icon: appStateSettings["outlinedIcons"]
        ? Icons.credit_score_outlined
        : Icons.credit_score_rounded,
    title: "change-to-bill-payment-question".tr(),
    description: "change-to-bill-payment-description"
        .tr()
        .replaceAll("{}", card.name),
    onCancel: () => popRoute(context, false),
    onCancelLabel: "cancel".tr(),
    onSubmit: () => popRoute(context, true),
    onSubmitLabel: "change".tr(),
  );
  return result == true ? card : null;
}
