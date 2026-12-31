import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/editWalletsPage.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class LoanRepayment {
  const LoanRepayment(this.wallet, this.date);
  final TransactionWallet wallet;
  final DateTime date;
}

// Asks when a one-time loan was paid back, and to or from which account.
// Closes with a LoanRepayment
class SettleLoanPopup extends StatefulWidget {
  const SettleLoanPopup({
    required this.title,
    required this.buttonLabel,
    required this.wallet,
    super.key,
  });
  final String title;
  final String buttonLabel;
  final TransactionWallet wallet;

  @override
  State<SettleLoanPopup> createState() => _SettleLoanPopupState();
}

class _SettleLoanPopupState extends State<SettleLoanPopup> {
  late TransactionWallet wallet = widget.wallet;
  DateTime date = DateTime.now();

  @override
  Widget build(BuildContext context) {
    return PopupFramework(
      title: widget.title,
      child: Column(
        children: [
          DateButton(
            internalPadding: EdgeInsetsDirectional.only(end: 5),
            initialSelectedDate: date,
            initialSelectedTime: TimeOfDay.fromDateTime(date),
            setSelectedDate: (picked) {
              date = date.copyWith(
                  year: picked.year, month: picked.month, day: picked.day);
            },
            setSelectedTime: (time) {
              date = date.copyWith(hour: time.hour, minute: time.minute);
            },
          ),
          SettingsContainer(
            title: wallet.name,
            description: "account".tr(),
            icon: appStateSettings["outlinedIcons"]
                ? Icons.account_balance_wallet_outlined
                : Icons.account_balance_wallet_rounded,
            onTap: () async {
              TransactionWallet? picked = await selectWalletPopup(
                context,
                selectedWallet: wallet,
                allowEditWallet: false,
              );
              if (picked != null && mounted) setState(() => wallet = picked);
            },
          ),
          SizedBox(height: 13),
          Button(
            label: widget.buttonLabel,
            onTap: () => popRoute(context, LoanRepayment(wallet, date)),
          ),
        ],
      ),
    );
  }
}
