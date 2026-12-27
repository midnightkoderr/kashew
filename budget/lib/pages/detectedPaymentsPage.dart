import 'package:budget/colors.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/amountPrivacy.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/detectedPayments.dart';
import 'package:budget/struct/initializeNotifications.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/noResults.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

// Opens the review list and shows how many payments are waiting
class DetectedPaymentsSetting extends StatefulWidget {
  const DetectedPaymentsSetting({super.key});

  @override
  State<DetectedPaymentsSetting> createState() =>
      _DetectedPaymentsSettingState();
}

class _DetectedPaymentsSettingState extends State<DetectedPaymentsSetting> {
  int count = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    int newCount = (await getDetectedPayments()).length;
    if (mounted) setState(() => count = newCount);
  }

  @override
  Widget build(BuildContext context) {
    return SettingsContainerOpenPage(
      openPage: DetectedPaymentsPage(),
      onClosed: _load,
      title: "detected-payments".tr() +
          (count > 0 ? " (" + count.toString() + ")" : ""),
      description: "detected-payments-description".tr(),
      icon: appStateSettings["outlinedIcons"]
          ? Icons.fact_check_outlined
          : Icons.fact_check_rounded,
    );
  }
}

class DetectedPaymentsPage extends StatefulWidget {
  const DetectedPaymentsPage({super.key});

  @override
  State<DetectedPaymentsPage> createState() => _DetectedPaymentsPageState();
}

class _DetectedPaymentsPageState extends State<DetectedPaymentsPage> {
  List<Map<String, dynamic>>? payments;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    List<Map<String, dynamic>> newPayments = await getDetectedPayments();
    if (mounted) setState(() => payments = newPayments);
  }

  Future<void> _dismissAll() async {
    dynamic result = await openPopup(
      context,
      icon: appStateSettings["outlinedIcons"]
          ? Icons.clear_all_outlined
          : Icons.clear_all_rounded,
      title: "dismiss-all-question".tr(),
      onCancel: () {
        popRoute(context, false);
      },
      onCancelLabel: "cancel".tr(),
      onSubmit: () {
        popRoute(context, true);
      },
      onSubmitLabel: "dismiss-all".tr(),
    );
    if (result != true) return;
    await clearDetectedPayments();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return PageFramework(
      dragDownToDismiss: true,
      title: "detected-payments".tr(),
      actions: [
        if ((payments ?? []).isNotEmpty)
          IconButton(
            padding: EdgeInsetsDirectional.all(15),
            tooltip: "dismiss-all".tr(),
            onPressed: _dismissAll,
            icon: Icon(appStateSettings["outlinedIcons"]
                ? Icons.clear_all_outlined
                : Icons.clear_all_rounded),
          ),
      ],
      listWidgets: [
        if (payments != null && payments!.isEmpty)
          NoResults(message: "no-detected-payments".tr()),
        for (Map<String, dynamic> payment in payments ?? [])
          DetectedPaymentEntry(
            key: ValueKey(payment["id"]),
            payment: payment,
            onTap: () async {
              await openDetectedPayment(context, payment);
              await _load();
            },
            onDismiss: () async {
              await removeDetectedPayment(payment["id"]);
              await _load();
            },
          ),
      ],
    );
  }
}

class DetectedPaymentEntry extends StatelessWidget {
  const DetectedPaymentEntry({
    required this.payment,
    required this.onTap,
    required this.onDismiss,
    super.key,
  });
  final Map<String, dynamic> payment;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    bool? income = payment["income"];
    double amount = double.tryParse(payment["amount"].toString()) ?? 0;
    String symbol =
        currenciesJSON[payment["currency"]]?["Symbol"]?.toString() ?? "";
    DateTime? date = DateTime.tryParse(payment["date"].toString());
    String app = payment["app"]?.toString() ?? "";

    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 15, end: 15, bottom: 10),
      child: Tappable(
        borderRadius: 15,
        color: Theme.of(context).colorScheme.secondaryContainer,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(
              start: 17, end: 5, top: 12, bottom: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFont(
                      text: AmountPrivacy.isHiding(
                              appStateSettings["hideAmounts"])
                          ? AmountPrivacy.hide(appStateSettings["hideAmounts"],
                              symbol: symbol)
                          : symbol +
                              NumberFormat(
                                      "#,##0.##", context.locale.toString())
                                  .format(amount),
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      textColor: income == null
                          ? null
                          : getColor(context,
                              income ? "incomeAmount" : "expenseAmount"),
                    ),
                    TextFont(
                      text: payment["title"]?.toString() ?? app,
                      fontSize: 16,
                      maxLines: 2,
                    ),
                    SizedBox(height: 3),
                    TextFont(
                      text: [
                        app,
                        if (date != null)
                          getWordedDateShort(date) +
                              " " +
                              getWordedTime(context.locale.toString(), date),
                      ].join(" • "),
                      fontSize: 13,
                      textColor: getColor(context, "textLight"),
                    ),
                    SizedBox(height: 5),
                    TextFont(
                      text: payment["text"]?.toString() ?? "",
                      fontSize: 13,
                      maxLines: 6,
                      textColor: getColor(context, "textLight"),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: "dismiss".tr(),
                onPressed: onDismiss,
                icon: Icon(appStateSettings["outlinedIcons"]
                    ? Icons.close_outlined
                    : Icons.close_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
