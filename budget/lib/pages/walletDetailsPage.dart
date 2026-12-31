import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/exchangeRatesPage.dart';
import 'package:budget/pages/addBudgetPage.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/addWalletPage.dart';
import 'package:budget/pages/creditDebtTransactionsPage.dart';
import 'package:budget/pages/homePage/homePageLineGraph.dart';
import 'package:budget/pages/homePage/homePageNetWorth.dart';
import 'package:budget/pages/pastBudgetsPage.dart';
import 'package:budget/pages/transactionFilters.dart';
import 'package:budget/pages/transactionsSearchPage.dart';
import 'package:budget/pages/upcomingOverdueTransactionsPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/struct/spendingSummaryHelper.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/budgetHistoryLineGraph.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/countNumber.dart';
import 'package:budget/widgets/creditCard.dart';
import 'package:budget/widgets/dropdownSelect.dart';
import 'package:budget/widgets/editRowEntry.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/iconButtonScaled.dart';
import 'package:budget/widgets/incomeExpenseTabSelector.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/navigationSidebar.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openContainerNavigation.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/periodCyclePicker.dart';
import 'package:budget/widgets/scrollbarWrap.dart';
import 'package:budget/widgets/selectedTransactionsAppBar.dart';
import 'package:budget/widgets/categoryEntry.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/pieChart.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/transactionEntries.dart';
import 'package:budget/widgets/transactionEntry/incomeAmountArrow.dart';
import 'package:budget/widgets/transactionEntry/transactionEntry.dart';
import 'package:budget/widgets/transactionsAmountBox.dart';
import 'package:budget/widgets/util/sliverPinnedOverlapInjector.dart';
import 'package:budget/widgets/util/widgetSize.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:budget/colors.dart';
import 'package:budget/widgets/viewAllTransactionsButton.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:provider/provider.dart';
import 'package:budget/widgets/fab.dart';
import 'package:budget/widgets/fadeIn.dart';
import 'package:async/async.dart' show StreamZip;
import 'package:sliver_tools/sliver_tools.dart';
import 'package:budget/widgets/util/fullPageDoubleColumnLayout.dart';
import 'package:budget/widgets/util/contextMenu.dart';

part 'walletDetailsGraphs.dart';
part 'walletDetailsWidgets.dart';

// Also known as the all spending page

DateTimeRange? createSafeDateTimeRange({DateTime? start, DateTime? end}) {
  if (start == null || end == null) {
    return null;
  } else if (start.isAfter(end)) {
    return DateTimeRange(start: end, end: start);
  } else if (start.isBefore(end)) {
    return DateTimeRange(start: start, end: end);
  } else if (start.isAtSameMomentAs(end) || start == end) {
    return DateTimeRange(start: start, end: start);
  }
  return null;
}

DateTimeRange? getDateTimeRangeForPassedSearchFilters(
    {required String cycleSettingsExtension,
    DateTimeRange? selectedDateTimeRange}) {
  if (selectedDateTimeRange != null) return selectedDateTimeRange;
  if (getStartDateOfSelectedCustomPeriod(cycleSettingsExtension) == null)
    return null;
  return createSafeDateTimeRange(
    start: getStartDateOfSelectedCustomPeriod(cycleSettingsExtension) ??
        DateTime.now().justDay(),
    end: getEndDateOfSelectedCustomPeriod(cycleSettingsExtension) ??
        DateTime.now().justDay(yearOffset: 100),
  );
}

class WatchedWalletDetailsPage extends StatelessWidget {
  const WatchedWalletDetailsPage({required this.walletPk, super.key});
  final String walletPk;
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<TransactionWallet>(
      stream: database.getWallet(walletPk),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          Color? accentColor = HexColor(snapshot.data?.colour);
          return CustomColorTheme(
            accentColor: snapshot.data?.colour == null ? null : accentColor,
            child: WalletDetailsPage(
              wallet: snapshot.data,
            ),
          );
        }
        return SizedBox.shrink();
      },
    );
  }
}

bool categoryIsSelectedOnAllSpending = false;

class WalletDetailsPage extends StatefulWidget {
  final TransactionWallet? wallet;
  final SearchFilters? initialSearchFilters;
  const WalletDetailsPage(
      {required this.wallet, this.initialSearchFilters, Key? key})
      : super(key: key);

  @override
  State<WalletDetailsPage> createState() => WalletDetailsPageState();
}

class WalletDetailsPageState extends State<WalletDetailsPage>
    with SingleTickerProviderStateMixin {
  late String listID = widget.wallet == null
      ? "All Spending Summary"
      : widget.wallet!.walletPk.toString() + " Wallet Summary";
  GlobalKey<PageFrameworkState> pageState = GlobalKey();
  SearchFilters? searchFilters;
  late ScrollController _scrollController = ScrollController();
  late TabController _tabController = TabController(
    length: widget.wallet == null ? 2 : 1,
    vsync: this,
    initialIndex: widget.wallet == null
        ? (appStateSettings["allSpendingLastPage"] == 1 ? 1 : 0)
        : 0,
  );

  DateTimeRange? selectedDateTimeRange;
  int? selectedDateTimeRangeIndex;

  bool appStateSettingsNetAllSpendingTotal =
      appStateSettings["netAllSpendingTotal"] == true;

  void scrollToTop() {
    pageState.currentState?.scrollToTop();
  }

  @override
  void initState() {
    _tabController.addListener(onTabController);
    searchFilters = SearchFilters();
    if (widget.initialSearchFilters != null) {
      searchFilters = widget.initialSearchFilters;
      selectedDateTimeRange = widget.initialSearchFilters?.dateTimeRange;
    } else if (widget.wallet == null) {
      // Removed allSpendingHistoryDismissedPremium
      searchFilters?.loadFilterString(
        appStateSettings["allSpendingSetFiltersString"],
        skipDateTimeRange: true,
        skipSearchQuery: true,
      );
    }
    super.initState();
  }

  void onTabController() {
    updateSettings(
      "allSpendingLastPage",
      _tabController.index == 1 ? 1 : 0,
      updateGlobalState: false,
    );
  }

  @override
  void dispose() {
    _tabController.removeListener(onTabController);
    _tabController.dispose();
    // PageFramework takes care of the dispose lifecycle
    // _scrollController.dispose();
    super.dispose();
  }

  void selectAllSpendingPeriod({bool onlyShowCycleOption = false}) async {
    await openBottomSheet(
      context,
      PopupFramework(
        title: "select-period".tr(),
        child: WalletPickerPeriodCycle(
          allWalletsSettingKey: null,
          cycleSettingsExtension: "",
          homePageWidgetDisplay: null,
          onlyShowCycleOption: onlyShowCycleOption,
        ),
      ),
    );
    setState(() {
      selectedDateTimeRange = null;
    });
    homePageStateKey.currentState?.refreshState();
  }

  void selectAllSpendingFilters() async {
    if (widget.wallet == null && searchFilters != null) {
      await openBottomSheet(
        context,
        PopupFramework(
          title: "filters".tr(),
          hasPadding: false,
          child: TransactionFiltersSelection(
            setSearchFilters: setSearchFilters,
            searchFilters: searchFilters!,
            clearSearchFilters: clearSearchFilters,
          ),
        ),
      );
      Future.delayed(Duration(milliseconds: 250), () {
        updateSettings(
          "allSpendingSetFiltersString",
          searchFilters?.getFilterString(),
          updateGlobalState: false,
        );
        setState(() {});
      });
      setState(() {});
      homePageStateKey.currentState?.refreshState();
    }
  }

  void clearSearchFilters() {
    searchFilters?.clearSearchFilters();
    updateSettings("allSpendingSetFiltersString", null,
        updateGlobalState: false);
    setState(() {});
  }

  void setSearchFilters(SearchFilters searchFilters) {
    this.searchFilters = searchFilters;
  }

  void changeSelectedDateRange(int delta) {
    int index = (selectedDateTimeRangeIndex ?? 0) - delta;
    if (selectedDateTimeRangeIndex != null && index >= 0) {
      setState(() {
        selectedDateTimeRangeIndex = index;
        selectedDateTimeRange = getCycleDateTimeRange(
          "",
          currentDate: getDatePastToDetermineBudgetDate(
            index,
            getCustomCycleTempBudget(""),
          ),
        );
      });
    }
  }

  List<Widget> _buildHistoryTab(BuildContext context) {
    return [
      AllSpendingPastSpendingGraph(
        appStateSettingsNetAllSpendingTotal:
            appStateSettingsNetAllSpendingTotal,
        searchFilters: searchFilters,
        onEntryTapped: (DateTimeRange tappedRange, int tappedRangeIndex) {
          setState(() {
            // Clear selection is tapped again when full split screen
            if (enableDoubleColumn(context) &&
                tappedRange == selectedDateTimeRange) {
              selectedDateTimeRange = null;
              selectedDateTimeRangeIndex = null;
            } else {
              selectedDateTimeRange = tappedRange;
              selectedDateTimeRangeIndex = tappedRangeIndex;
            }
          });
          Future.delayed(Duration(milliseconds: 100), () {
            _tabController.animateTo(0);
          });
        },
        selectedDateTimeRange: selectedDateTimeRange,
      )
    ];
  }

  Widget _buildSelectedTabHistory(BuildContext context) {
    return Builder(builder: (context) {
      String selectedRecurrenceDisplay = "";
      Budget tempBudget = getCustomCycleTempBudget("");
      if (tempBudget.periodLength == 1) {
        selectedRecurrenceDisplay = tempBudget.periodLength.toString() +
            " " +
            nameRecurrence[tempBudget.reoccurrence]
                .toString()
                .toLowerCase()
                .tr()
                .toLowerCase();
      } else {
        selectedRecurrenceDisplay = tempBudget.periodLength.toString() +
            " " +
            namesRecurrence[tempBudget.reoccurrence]
                .toString()
                .toLowerCase()
                .tr()
                .toLowerCase();
      }
      return SelectedPeriodHeaderLabel(
        color: Theme.of(context).colorScheme.secondaryContainer,
        textColor: Theme.of(context).colorScheme.onSecondaryContainer,
        text: selectedRecurrenceDisplay,
        onTap: () {
          selectAllSpendingPeriod(onlyShowCycleOption: true);
        },
        iconData: appStateSettings["outlinedIcons"]
            ? Icons.restart_alt_outlined
            : Icons.restart_alt_rounded,
      );
    });
  }

  Widget _buildHistorySettingsButton(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 7),
      child: ButtonIcon(
        key: ValueKey(2),
        onTap: () {
          openBottomSheet(
            context,
            PopupFramework(
              title: "settings".tr(),
              hasPadding: true,
              child: Column(
                children: [
                  SettingsContainerDropdown(
                    enableBorderRadius: true,
                    title: "spending-totals".tr(),
                    icon: appStateSettings["outlinedIcons"]
                        ? Icons.create_new_folder_outlined
                        : Icons.create_new_folder_rounded,
                    initial: appStateSettings["netAllSpendingTotal"].toString(),
                    items: ["false", "true"],
                    onChanged: (value) {
                      updateSettings("netAllSpendingTotal", value == "true",
                          updateGlobalState: false);
                      setState(() {
                        appStateSettingsNetAllSpendingTotal = value == "true";
                      });
                    },
                    getLabel: (item) {
                      if (item == "true") {
                        return "cumulative".tr();
                      } else if (item == "false") {
                        return "per-period".tr();
                      } else {
                        return "";
                      }
                    },
                  ),
                ],
              ),
            ),
          );
        },
        icon: appStateSettings["outlinedIcons"]
            ? Icons.tune_outlined
            : Icons.tune_rounded,
      ),
    );
  }

  Widget _buildFiltersButton(BuildContext context) {
    return AnimatedSwitcher(
      duration: Duration(milliseconds: 500),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 7),
        child: ButtonIcon(
          key: ValueKey(
            searchFilters?.isClear(ignoreDateTimeRange: true),
          ),
          color: searchFilters?.isClear(ignoreDateTimeRange: true) == true
              ? null
              : Theme.of(context).colorScheme.tertiaryContainer,
          iconColor: searchFilters?.isClear(ignoreDateTimeRange: true) == true
              ? null
              : Theme.of(context).colorScheme.onTertiaryContainer,
          onTap: () {
            selectAllSpendingFilters();
          },
          icon: appStateSettings["outlinedIcons"]
              ? Icons.filter_alt_outlined
              : Icons.filter_alt_rounded,
        ),
      ),
    );
  }

  Widget _buildPeriodAndFilterHeader(
    BuildContext context,
    Widget selectedTabCurrent,
    Widget selectedTabHistory,
    Widget Function(VoidCallback onTap) selectedTabPeriodSelected,
    Widget clearSelectedPeriodButton,
    Widget historySettingsButton,
    Widget selectFiltersButton,
  ) {
    return Padding(
      padding: EdgeInsetsDirectional.symmetric(
          horizontal: getHorizontalPaddingConstrained(
                context,
                enabled: enableDoubleColumn(context) == false &&
                    widget.wallet == null,
              ) +
              13),
      child: IncomeExpenseTabSelector(
        hasBorderRadius: true,
        onTabChanged: (_) {},
        initialTabIsIncome: appStateSettings["allSpendingLastPage"] == 1,
        showIcons: false,
        tabController: _tabController,
        expenseLabel: "current".tr(),
        incomeLabel: "history".tr(),
        expenseCustomIcon: Icon(
          appStateSettings["outlinedIcons"]
              ? Icons.event_note_outlined
              : Icons.event_note_rounded,
        ),
        incomeCustomIcon: Icon(
          appStateSettings["outlinedIcons"]
              ? Icons.history_outlined
              : Icons.history_rounded,
        ),
        belowWidgetBuilder: (bool selectedHistoryTab) {
          return Padding(
            padding: EdgeInsetsDirectional.only(top: 10),
            child: Row(
              children: [
                // Expanded(
                //   child: AnimatedSwitcher(
                //     duration: Duration(milliseconds: 500),
                //     child: OutlinedButtonStacked(
                //       key: ValueKey(getLabelOfSelectedCustomPeriod("")),
                //       fontSize: 18.5,
                //       borderRadius: 10,
                //       padding: EdgeInsetsDirectional.symmetric(
                //           horizontal: 10, vertical: 5),
                //       text: getLabelOfSelectedCustomPeriod(""),
                //       iconData: appStateSettings["outlinedIcons"]
                //           ? Icons.timelapse_outlined
                //           : Icons.timelapse_rounded,
                //       onTap: () {
                //         selectAllSpendingPeriod();
                //       },
                //       alignBeside: true,
                //     ),
                //   ),
                // ),
                Expanded(
                  child: AnimatedBuilder(
                    animation: _tabController.animation!,
                    builder: (BuildContext context, Widget? child) {
                      double animationProgress =
                          _tabController.animation?.value ?? 0;
                      return ClipRRect(
                        borderRadius: BorderRadiusDirectional.circular(
                            getPlatform() == PlatformOS.isIOS ? 10 : 15),
                        child: Stack(
                          alignment: AlignmentDirectional.center,
                          children: [
                            IgnorePointer(
                              ignoring: animationProgress > 0.5,
                              child: Transform.translate(
                                offset: Offset(-animationProgress * 100, 0),
                                child: Opacity(
                                  opacity: 1 - animationProgress,
                                  child: selectedTabCurrent,
                                ),
                              ),
                            ),
                            IgnorePointer(
                              ignoring: animationProgress < 0.5,
                              child: Transform.translate(
                                offset:
                                    Offset((1 - animationProgress) * 100, 0),
                                child: Opacity(
                                  opacity: animationProgress,
                                  child: selectedTabHistory,
                                ),
                              ),
                            ),
                            selectedTabPeriodSelected(() {
                              if (animationProgress > 0.5) {
                                selectAllSpendingPeriod(
                                    onlyShowCycleOption: true);
                              } else {
                                selectAllSpendingPeriod(
                                    onlyShowCycleOption: false);
                              }
                            }),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Stack(
                  alignment: AlignmentDirectional.center,
                  children: [
                    historySettingsButton,
                    clearSelectedPeriodButton,
                  ],
                ),
                selectFiltersButton,
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildAppliedFilterChips(BuildContext context) {
    return searchFilters != null && widget.wallet == null
            ? Padding(
                padding: EdgeInsetsDirectional.symmetric(
                  horizontal: getHorizontalPaddingConstrained(
                    context,
                    enabled: enableDoubleColumn(context) == false &&
                        widget.wallet == null,
                  ),
                ),
                child: AppliedFilterChips(
                  padding: EdgeInsetsDirectional.only(top: 10),
                  searchFilters: searchFilters!,
                  openFiltersSelection: () {
                    selectAllSpendingFilters();
                  },
                  clearSearchFilters: clearSearchFilters,
                ),
              )
            : SizedBox.shrink();
  }

  Widget _buildNetTotal(BuildContext context, List<String>? walletPks) {
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 13),
      child: Padding(
        padding: EdgeInsetsDirectional.symmetric(
            horizontal: getHorizontalPaddingConstrained(
          context,
          enabled:
              enableDoubleColumn(context) == false && widget.wallet == null,
        )),
        child: widget.wallet?.isCredit == true
            ? CreditCardSummary(
                card: widget.wallet!,
                openPage: TransactionsSearchPage(
                  initialFilters:
                      SearchFilters().copyWith(walletPks: walletPks),
                ),
              )
            : TransactionsAmountBox(
          onLongPress: () {
            if (widget.wallet == null) {
              selectAllSpendingPeriod();
            }
          },
          label:
              widget.wallet != null ? "account-total".tr() : "net-total".tr(),
          getTextColor: appStateSettings["netTotalsColorful"] != true
              ? null
              : (double amount) {
                  double? roundedWalletWithTotal = (double.tryParse(
                      absoluteZero(amount)
                          .toStringAsFixed(widget.wallet?.decimals ?? 2)));
                  return appStateSettings["netTotalsColorful"] == true
                      ? (roundedWalletWithTotal == 0
                          ? getColor(context, "black")
                          : amount > 0
                              ? getColor(context, "incomeAmount")
                              : getColor(context, "expenseAmount"))
                      : getColor(context, "black");
                },
          absolute: false,
          currencyKey: Provider.of<AllWallets>(context)
              .indexedByPk[appStateSettings["selectedWalletPk"]]
              ?.currency,
          totalWithCountStream: database.watchTotalWithCountOfWallet(
            isIncome: null,
            allWallets: Provider.of<AllWallets>(context),
            cycleSettingsExtension: "",
            // When wallet type is normal, forcefully show all time for net-spending
            followCustomPeriodCycle: widget.wallet == null ? true : false,
            searchFilters: widget.wallet != null
                ? SearchFilters().copyWith(walletPks: walletPks)
                : (searchFilters ?? SearchFilters())
                    .copyWith(walletPks: walletPks),
            forcedDateTimeRange: selectedDateTimeRange,
          ),
          textColor: getColor(context, "black"),
          openPage: TransactionsSearchPage(
            initialFilters: widget.wallet != null
                ? SearchFilters().copyWith(walletPks: walletPks)
                : (searchFilters == null ? SearchFilters() : searchFilters)
                    ?.copyWith(
                    dateTimeRange: getDateTimeRangeForPassedSearchFilters(
                      cycleSettingsExtension: "",
                      selectedDateTimeRange: selectedDateTimeRange,
                    ),
                    walletPks: walletPks,
                  ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildCurrentTab(
    BuildContext context,
    List<String>? walletPks,
    Widget selectedTabCurrent,
    Widget totalNetContainer,
  ) {
    return [
      if (widget.wallet == null)
        SliverToBoxAdapter(child: MissingExchangeRatesBox()),
      SliverToBoxAdapter(
        child: Column(
          children: [
            SizedBox(height: 10),
            if (widget.wallet == null)
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: 13),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(child: totalNetContainer),
                  ],
                ),
              ),
            if (widget.wallet != null)
              Padding(
                padding: EdgeInsetsDirectional.symmetric(
                    horizontal: 13 + getHorizontalPaddingConstrained(context)),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.only(bottom: 13),
                      child: selectedTabCurrent,
                    ),
                    // TipBox(
                    //   padding: const EdgeInsetsDirectional.only(bottom: 13),
                    //   onTap: () {
                    //     pushRoute(
                    //       context,
                    //       WalletDetailsPage(
                    //         wallet: null,
                    //       ),
                    //     );
                    //   },
                    //   text: "view-all-spending-page-tip".tr(),
                    //   settingsString: "allSpendingPageTip",
                    // ),
                  ],
                ),
              ),
            _buildTotals(context, walletPks),
            // Padding(
            //   padding: const EdgeInsetsDirectional.only(bottom: 13, start: 13, end: 13),
            //   child: Padding(
            //     padding: EdgeInsetsDirectional.symmetric(
            //       horizontal: getHorizontalPaddingConstrained(context),
            //     ),
            //     child: Row(
            //       crossAxisAlignment: CrossAxisAlignment.center,
            //       mainAxisAlignment: MainAxisAlignment.center,
            //       children: [
            //         Expanded(
            //           child: TransactionsAmountBox(
            //             onLongPress: () {
            //               selectAllSpendingPeriod();
            //             },
            //             label: "expense".tr(),
            //             textColor: getColor(context, "expenseAmount"),
            //             totalWithCountStream:
            //                 database.watchTotalWithCountOfWallet(
            //               isIncome: false,
            //               allWallets: Provider.of<AllWallets>(context),
            //               followCustomPeriodCycle: widget.wallet == null,
            //               cycleSettingsExtension: "",
            //               searchFilters: (searchFilters ?? SearchFilters())
            //                   .copyWith(walletPks: walletPks),
            //               forcedDateTimeRange: selectedDateTimeRange,
            //               onlyIncomeAndExpense: true,
            //             ),
            //             openPage: TransactionsSearchPage(
            //               initialFilters: (searchFilters == null
            //                       ? SearchFilters()
            //                       : searchFilters)
            //                   ?.copyWith(
            //                 dateTimeRange:
            //                     getDateTimeRangeForPassedSearchFilters(
            //                         cycleSettingsExtension: "",
            //                         selectedDateTimeRange:
            //                             selectedDateTimeRange),
            //                 walletPks: walletPks,
            //                 expenseIncome: [ExpenseIncome.expense],
            //               ),
            //             ),
            //           ),
            //         ),
            //         SizedBox(width: 13),
            //         Expanded(
            //           child: TransactionsAmountBox(
            //             onLongPress: () {
            //               selectAllSpendingPeriod();
            //             },
            //             label: "income".tr(),
            //             textColor: getColor(context, "incomeAmount"),
            //             totalWithCountStream:
            //                 database.watchTotalWithCountOfWallet(
            //               isIncome: true,
            //               allWallets: Provider.of<AllWallets>(context),
            //               followCustomPeriodCycle: widget.wallet == null,
            //               cycleSettingsExtension: "",
            //               searchFilters: (searchFilters ?? SearchFilters())
            //                   .copyWith(walletPks: walletPks),
            //               forcedDateTimeRange: selectedDateTimeRange,
            //               onlyIncomeAndExpense: true,
            //             ),
            //             openPage: TransactionsSearchPage(
            //               initialFilters: (searchFilters == null
            //                       ? SearchFilters()
            //                       : searchFilters)
            //                   ?.copyWith(
            //                 dateTimeRange:
            //                     getDateTimeRangeForPassedSearchFilters(
            //                         cycleSettingsExtension: "",
            //                         selectedDateTimeRange:
            //                             selectedDateTimeRange),
            //                 walletPks: walletPks,
            //                 expenseIncome: [ExpenseIncome.income],
            //               ),
            //             ),
            //           ),
            //         ),
            //       ],
            //     ),
            //   ),
            // ),
            WalletDetailsLineGraph(
              walletPks: walletPks,
              followCustomPeriodCycle: true,
              cycleSettingsExtension: "",
              searchFilters: (searchFilters ?? SearchFilters())
                  .copyWith(walletPks: walletPks),
              selectedDateTimeRange: selectedDateTimeRange,
            ),
          ],
        ),
      ),
      WalletDetailsCategorySelection(
        walletPks: walletPks,
        searchFilters: searchFilters,
        selectedDateTimeRange: selectedDateTimeRange,
        wallet: widget.wallet,
        listID: listID,
        getDateTimeRangeForPassedSearchFilters: () =>
            getDateTimeRangeForPassedSearchFilters(
          cycleSettingsExtension: "",
          selectedDateTimeRange: selectedDateTimeRange,
        ),
      ),
      SliverToBoxAdapter(child: SizedBox(height: 40)),
    ];
  }

  Widget _buildTotals(BuildContext context, List<String>? walletPks) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(
          bottom: 13, start: 13, end: 13),
      child: Padding(
        padding: EdgeInsetsDirectional.symmetric(
            horizontal: getHorizontalPaddingConstrained(
          context,
          enabled: (enableDoubleColumn(context) == false &&
                  widget.wallet == null) ||
              widget.wallet != null,
        )),
        child: Container(
          decoration: BoxDecoration(
            color: getColor(context, "lightDarkAccentHeavyLight"),
            boxShadow: boxShadowCheck(boxShadowGeneral(context)),
            borderRadius: BorderRadiusDirectional.circular(15),
          ),
          child: ClipRRect(
            borderRadius: BorderRadiusDirectional.circular(15),
            child: Column(
              mainAxisSize: MainAxisSize.max,
              children: [
                SizedBox(height: 10),
                if (widget.wallet != null)
                  AmountSpentEntryRow(
                    hide: getDateTimeRangeForPassedSearchFilters(
                            cycleSettingsExtension: "",
                            selectedDateTimeRange:
                                selectedDateTimeRange) ==
                        null,
                    openPage: TransactionsSearchPage(
                      initialFilters: (searchFilters == null
                              ? SearchFilters()
                              : searchFilters)
                          ?.copyWith(
                        dateTimeRange:
                            getDateTimeRangeForPassedSearchFilters(
                                cycleSettingsExtension: "",
                                selectedDateTimeRange:
                                    selectedDateTimeRange),
                        walletPks: walletPks,
                      ),
                    ),
                    absolute: false,
                    textColor: getColor(context, "black"),
                    label: "net-total".tr(),
                    totalWithCountStream:
                        database.watchTotalWithCountOfWallet(
                      isIncome: null,
                      allWallets: Provider.of<AllWallets>(context),
                      cycleSettingsExtension: "",
                      followCustomPeriodCycle: true,
                      searchFilters: widget.wallet != null
                          ? SearchFilters()
                              .copyWith(walletPks: walletPks)
                          : (searchFilters ?? SearchFilters())
                              .copyWith(walletPks: walletPks),
                      forcedDateTimeRange: selectedDateTimeRange,
                    ),
                  ),
                AmountSpentEntryRow(
                  forceShow: true,
                  openPage: TransactionsSearchPage(
                    initialFilters: (searchFilters == null
                            ? SearchFilters()
                            : searchFilters)
                        ?.copyWith(
                      dateTimeRange:
                          getDateTimeRangeForPassedSearchFilters(
                              cycleSettingsExtension: "",
                              selectedDateTimeRange:
                                  selectedDateTimeRange),
                      walletPks: walletPks,
                      expenseIncome: [ExpenseIncome.expense],
                    ),
                  ),
                  textColor: getColor(context, "expenseAmount"),
                  label: "expense".tr(),
                  totalWithCountStream:
                      database.watchTotalWithCountOfWallet(
                    isIncome: false,
                    allWallets: Provider.of<AllWallets>(context),
                    followCustomPeriodCycle: widget.wallet == null,
                    cycleSettingsExtension: "",
                    searchFilters: (searchFilters ?? SearchFilters())
                        .copyWith(walletPks: walletPks),
                    forcedDateTimeRange: selectedDateTimeRange,
                    onlyIncomeAndExpense: true,
                  ),
                ),
                AmountSpentEntryRow(
                  forceShow: true,
                  openPage: TransactionsSearchPage(
                    initialFilters: (searchFilters == null
                            ? SearchFilters()
                            : searchFilters)
                        ?.copyWith(
                      dateTimeRange:
                          getDateTimeRangeForPassedSearchFilters(
                              cycleSettingsExtension: "",
                              selectedDateTimeRange:
                                  selectedDateTimeRange),
                      walletPks: walletPks,
                      expenseIncome: [ExpenseIncome.income],
                    ),
                  ),
                  textColor: getColor(context, "incomeAmount"),
                  label: "income".tr(),
                  totalWithCountStream:
                      database.watchTotalWithCountOfWallet(
                    isIncome: true,
                    allWallets: Provider.of<AllWallets>(context),
                    followCustomPeriodCycle: widget.wallet == null,
                    cycleSettingsExtension: "",
                    searchFilters: (searchFilters ?? SearchFilters())
                        .copyWith(walletPks: walletPks),
                    forcedDateTimeRange: selectedDateTimeRange,
                    onlyIncomeAndExpense: true,
                  ),
                ),
                StreamBuilder<TransactionCategory?>(
                    stream: database.watchBalanceCorrectionCategory(),
                    builder: (context, snapshot) {
                      TransactionCategory? category = snapshot.data;
                      SearchFilters rowFilters =
                          (searchFilters ?? SearchFilters()).copyWith(
                        categoryPks: ["0"],
                        dateTimeRange:
                            getDateTimeRangeForPassedSearchFilters(
                                cycleSettingsExtension: "",
                                selectedDateTimeRange:
                                    selectedDateTimeRange),
                        walletPks: walletPks,
                        objectiveLoanPks: [null],
                      );
                      return AmountSpentEntryRow(
                        hide: category == null,
                        openPage: TransactionsSearchPage(
                          initialFilters: rowFilters,
                        ),
                        textColor: getColor(context, "black"),
                        label: category?.name ?? "",
                        absolute: false,
                        totalWithCountStream: database
                            .watchTotalCountOfTransactionsWithSearchFilters(
                          allWallets: Provider.of<AllWallets>(context),
                          followCustomPeriodCycle:
                              widget.wallet == null,
                          cycleSettingsExtension: "",
                          searchFilters: rowFilters,
                          forcedDateTimeRange: selectedDateTimeRange,
                        ),
                      );
                    }),
                _buildLentRow(context, walletPks),
                _buildBorrowedRow(context, walletPks),
                _buildUpcomingRow(context, walletPks),
                _buildOverdueRow(context, walletPks),
                SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLentRow(BuildContext context, List<String>? walletPks) {
    return AmountSpentEntryRow(
      openPage: widget.wallet == null &&
              searchFilters?.isClear() == true &&
              selectedDateTimeRange == null
          ? CreditDebtTransactions(isCredit: true)
          : TransactionsSearchPage(
              initialFilters: (searchFilters == null
                      ? SearchFilters()
                      : searchFilters)
                  ?.copyWith(
                dateTimeRange:
                    getDateTimeRangeForPassedSearchFilters(
                        cycleSettingsExtension: "",
                        selectedDateTimeRange:
                            selectedDateTimeRange),
                walletPks: walletPks,
                transactionTypes: [
                  TransactionSpecialType.credit
                ],
              ),
            ),
      textColor: getColor(context, "unPaidUpcoming"),
      label: "lent".tr(),
      absolute: false,
      invertSign: true,
      totalWithCountStream:
          database.watchTotalWithCountOfCreditDebt(
        isCredit: true,
        allWallets: Provider.of<AllWallets>(context),
        followCustomPeriodCycle: widget.wallet == null,
        cycleSettingsExtension: "",
        searchFilters: (searchFilters ?? SearchFilters())
            .copyWith(walletPks: walletPks),
        forcedDateTimeRange: selectedDateTimeRange,
        selectedTab: null,
      ),
      totalWithCountStream2: database
          .watchTotalWithCountOfCreditDebtLongTermLoansOffset(
        isCredit: true,
        allWallets: Provider.of<AllWallets>(context),
        followCustomPeriodCycle: widget.wallet == null,
        cycleSettingsExtension: "",
        searchFilters: (searchFilters ?? SearchFilters())
            .copyWith(walletPks: walletPks),
        forcedDateTimeRange: selectedDateTimeRange,
        selectedTab: null,
      ),
    );
  }

  Widget _buildBorrowedRow(BuildContext context, List<String>? walletPks) {
    return AmountSpentEntryRow(
      openPage: widget.wallet == null &&
              searchFilters?.isClear() == true &&
              selectedDateTimeRange == null
          ? CreditDebtTransactions(isCredit: false)
          : TransactionsSearchPage(
              initialFilters: (searchFilters == null
                      ? SearchFilters()
                      : searchFilters)
                  ?.copyWith(
                dateTimeRange:
                    getDateTimeRangeForPassedSearchFilters(
                        cycleSettingsExtension: "",
                        selectedDateTimeRange:
                            selectedDateTimeRange),
                walletPks: walletPks,
                transactionTypes: [
                  TransactionSpecialType.debt
                ],
              ),
            ),
      textColor: getColor(context, "unPaidOverdue"),
      label: "borrowed".tr(),
      absolute: false,
      invertSign: false,
      totalWithCountStream:
          database.watchTotalWithCountOfCreditDebt(
        isCredit: false,
        allWallets: Provider.of<AllWallets>(context),
        followCustomPeriodCycle: widget.wallet == null,
        cycleSettingsExtension: "",
        searchFilters: (searchFilters ?? SearchFilters())
            .copyWith(walletPks: walletPks),
        forcedDateTimeRange: selectedDateTimeRange,
        selectedTab: null,
      ),
      totalWithCountStream2: database
          .watchTotalWithCountOfCreditDebtLongTermLoansOffset(
        isCredit: false,
        allWallets: Provider.of<AllWallets>(context),
        followCustomPeriodCycle: widget.wallet == null,
        cycleSettingsExtension: "",
        searchFilters: (searchFilters ?? SearchFilters())
            .copyWith(walletPks: walletPks),
        forcedDateTimeRange: selectedDateTimeRange,
        selectedTab: null,
      ),
    );
  }

  Widget _buildUpcomingRow(BuildContext context, List<String>? walletPks) {
    return AmountSpentEntryRow(
      openPage: widget.wallet == null &&
              searchFilters?.isClear() == true &&
              selectedDateTimeRange == null
          ? UpcomingOverdueTransactions(
              overdueTransactions: false)
          : TransactionsSearchPage(
              initialFilters: (searchFilters == null
                      ? SearchFilters()
                      : searchFilters)
                  ?.copyWith(
                dateTimeRange:
                    getDateTimeRangeForPassedSearchFilters(
                              cycleSettingsExtension: "",
                              selectedDateTimeRange:
                                  selectedDateTimeRange,
                            ) ==
                            null
                        ? null
                        : createSafeDateTimeRange(
                            start: DateTime.now(),
                            end:
                                getDateTimeRangeForPassedSearchFilters(
                              cycleSettingsExtension: "",
                              selectedDateTimeRange:
                                  selectedDateTimeRange,
                            )?.end,
                          ),
                walletPks: walletPks,
                transactionTypes: [
                  TransactionSpecialType.upcoming,
                  TransactionSpecialType.repetitive,
                  TransactionSpecialType.subscription,
                ],
                paidStatus: [PaidStatus.notPaid],
              ),
            ),
      textColor: getColor(context, "textLight"),
      label: "upcoming".tr(),
      absolute: false,
      totalWithCountStream:
          database.watchTotalWithCountOfUpcomingOverdue(
        isOverdueTransactions: false,
        allWallets: Provider.of<AllWallets>(context),
        followCustomPeriodCycle: widget.wallet == null,
        cycleSettingsExtension: "",
        searchFilters: searchFilters?.copyWith(
          walletPks: walletPks,
        ),
        forcedDateTimeRange: selectedDateTimeRange,
      ),
    );
  }

  Widget _buildOverdueRow(BuildContext context, List<String>? walletPks) {
    return AmountSpentEntryRow(
      openPage: widget.wallet == null &&
              searchFilters?.isClear() == true &&
              selectedDateTimeRange == null
          ? UpcomingOverdueTransactions(
              overdueTransactions: true)
          : TransactionsSearchPage(
              initialFilters: (searchFilters == null
                      ? SearchFilters()
                      : searchFilters)
                  ?.copyWith(
                dateTimeRange:
                    getDateTimeRangeForPassedSearchFilters(
                              cycleSettingsExtension: "",
                              selectedDateTimeRange:
                                  selectedDateTimeRange,
                            ) ==
                            null
                        ? null
                        : createSafeDateTimeRange(
                            start:
                                getDateTimeRangeForPassedSearchFilters(
                              cycleSettingsExtension: "",
                              selectedDateTimeRange:
                                  selectedDateTimeRange,
                            )?.start,
                            end: DateTime.now(),
                          ),
                walletPks: walletPks,
                transactionTypes: [
                  TransactionSpecialType.upcoming,
                  TransactionSpecialType.repetitive,
                  TransactionSpecialType.subscription,
                ],
                paidStatus: [PaidStatus.notPaid],
              ),
            ),
      textColor: getColor(context, "textLight"),
      label: "overdue".tr(),
      absolute: false,
      totalWithCountStream:
          database.watchTotalWithCountOfUpcomingOverdue(
        isOverdueTransactions: true,
        allWallets: Provider.of<AllWallets>(context),
        followCustomPeriodCycle: widget.wallet == null,
        cycleSettingsExtension: "",
        searchFilters: searchFilters?.copyWith(
          walletPks: walletPks,
        ),
        forcedDateTimeRange: selectedDateTimeRange,
      ),
    );
  }

  List<Widget> _buildActions(
    BuildContext context,
    Widget historySettingsButtonAlwaysShow,
    Widget selectFiltersButton,
  ) {
    return enableDoubleColumn(context) && widget.wallet == null
        ? [
            historySettingsButtonAlwaysShow,
            selectFiltersButton,
            SizedBox(width: 20),
          ]
        : [
            if (widget.wallet != null)
              CustomPopupMenuButton(
                showButtons: enableDoubleColumn(context),
                keepOutFirst: true,
                items: [
                  DropdownItemMenu(
                    id: "edit-account",
                    label: "edit-account".tr(),
                    icon: appStateSettings["outlinedIcons"]
                        ? Icons.edit_outlined
                        : Icons.edit_rounded,
                    action: () {
                      pushRoute(
                        context,
                        AddWalletPage(
                          wallet: widget.wallet,
                          routesToPopAfterDelete:
                              RoutesToPopAfterDelete.All,
                        ),
                      );
                    },
                  ),
                  DropdownItemMenu(
                    id: "correct-total-balance",
                    label: "correct-total-balance".tr(),
                    icon: appStateSettings["outlinedIcons"]
                        ? Icons.library_add_outlined
                        : Icons.library_add_rounded,
                    action: () {
                      openBottomSheet(
                        context,
                        fullSnap: true,
                        CorrectBalancePopup(wallet: widget.wallet!),
                      );
                    },
                  ),
                  DropdownItemMenu(
                    id: "transfer-balance",
                    label: "transfer-balance".tr(),
                    icon: appStateSettings["outlinedIcons"]
                        ? Icons.compare_arrows_outlined
                        : Icons.compare_arrows_rounded,
                    action: () {
                      openBottomSheet(
                        context,
                        fullSnap: true,
                        TransferBalancePopup(
                            wallet: widget.wallet!, allowEditWallet: false),
                      );
                    },
                  ),
                ],
              ),
            if (widget.wallet == null)
              AppBarIconAppear(
                scrollController: _scrollController,
                child: CustomPopupMenuButton(
                  showButtons: true,
                  keepOutFirst: true,
                  items: [
                    // DropdownItemMenu(
                    //   id: "select-period",
                    //   label: "select-period-tooltip".tr(),
                    //   icon: appStateSettings["outlinedIcons"]
                    //       ? Icons.timelapse_outlined
                    //       : Icons.timelapse_rounded,
                    //   action: () async {
                    //     selectAllSpendingPeriod();
                    //   },
                    // ),
                    DropdownItemMenu(
                      id: "filters",
                      label: "filters".tr(),
                      icon: appStateSettings["outlinedIcons"]
                          ? Icons.filter_alt_outlined
                          : Icons.filter_alt_rounded,
                      action: () async {
                        selectAllSpendingFilters();
                      },
                      selected: searchFilters?.isClear(
                              ignoreDateTimeRange: true) ==
                          false,
                    ),
                  ],
                ),
              ),
          ];
  }

  Widget _buildPeriodSwitcher(BuildContext context, String timeRangeString) {
    return AnimatedBuilder(
      animation: _tabController.animation!,
      builder: (BuildContext context, Widget? child) {
        double animationProgress = _tabController.animation!.value;
        return SelectedPeriodAppBar(
          scrollController: _scrollController,
          forceHide: selectedDateTimeRange == null,
          animationProgress: animationProgress,
          selectPeriodContent: Padding(
            padding:
                const EdgeInsetsDirectional.only(bottom: 3, top: 3),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 10),
                  child: DisabledButton(
                    disabled: selectedDateTimeRangeIndex == null,
                    child: IconButtonScaled(
                      iconData: appStateSettings["outlinedIcons"]
                          ? Icons.chevron_left_outlined
                          : Icons.chevron_left_rounded,
                      iconSize: 18,
                      scale: 1,
                      onTap: () {
                        changeSelectedDateRange(-1);
                      },
                    ),
                  ),
                ),
                Flexible(
                  child: AnimatedSizeSwitcher(
                    child: TextFont(
                      key: ValueKey(timeRangeString),
                      text: timeRangeString,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      textAlign: TextAlign.center,
                      textColor: Theme.of(context)
                          .colorScheme
                          .onSecondaryContainer,
                      maxLines: 2,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 10),
                  child: DisabledButton(
                    disabled: selectedDateTimeRangeIndex == null ||
                        selectedDateTimeRangeIndex == 0,
                    child: IconButtonScaled(
                      iconData: appStateSettings["outlinedIcons"]
                          ? Icons.chevron_right_outlined
                          : Icons.chevron_right_rounded,
                      iconSize: 18,
                      scale: 1,
                      onTap: () {
                        changeSelectedDateRange(1);
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Make the information displayed follow the date range of search filters
    // Force set date time range in case its set back to null we want to override its original value
    searchFilters = searchFilters?.copyWith(
      dateTimeRange: getDateTimeRangeForPassedSearchFilters(
          cycleSettingsExtension: "",
          selectedDateTimeRange: selectedDateTimeRange),
      forceSetDateTimeRange: true,
    );

    List<String>? walletPks =
        widget.wallet == null ? null : [widget.wallet?.walletPk ?? ""];

    // if (widget.wallet == null &&
    //     appStateSettings["allSpendingAllWallets"] == false) {
    //   walletPks = [];
    //   for (TransactionWallet wallet in Provider.of<AllWallets>(context).list) {
    //     if ((wallet.homePageWidgetDisplay ?? [])
    //         .contains(HomePageWidgetDisplay.AllSpending)) {
    //       walletPks.add(wallet.walletPk);
    //     }
    //   }
    // }

    List<Widget> historyTabPage = _buildHistoryTab(context);

    Widget selectedTabCurrent = SelectedPeriodHeaderLabel(
      color: Theme.of(context).colorScheme.secondaryContainer,
      textColor: Theme.of(context).colorScheme.onSecondaryContainer,
      text: getLabelOfSelectedCustomPeriod(""),
      onTap: () {
        selectAllSpendingPeriod();
      },
      iconData: appStateSettings["outlinedIcons"]
          ? Icons.timelapse_outlined
          : Icons.timelapse_rounded,
    );

    Widget selectedTabHistory = _buildSelectedTabHistory(context);

    String timeRangeString = "";
    if (selectedDateTimeRange != null) {
      String startDateString = getWordedDateShort(selectedDateTimeRange!.start);
      String endDateString = getWordedDateShort(selectedDateTimeRange!.end);
      timeRangeString = startDateString == endDateString
          ? startDateString
          : startDateString + " – " + endDateString;
    }

    Widget Function(VoidCallback onTap) selectedTabPeriodSelected =
        (VoidCallback onTap) => AnimatedSwitcher(
              duration: Duration(milliseconds: 500),
              child: selectedDateTimeRange == null
                  ? Container(
                      key: ValueKey(selectedDateTimeRange),
                    )
                  : SelectedPeriodHeaderLabel(
                      key: ValueKey(selectedDateTimeRange),
                      color: Theme.of(context).colorScheme.tertiaryContainer,
                      textColor:
                          Theme.of(context).colorScheme.onTertiaryContainer,
                      text: selectedDateTimeRange != null
                          ? timeRangeString
                          : getLabelOfSelectedCustomPeriod(""),
                      onTap: onTap,
                      iconData: appStateSettings["outlinedIcons"]
                          ? Icons.timelapse_outlined
                          : Icons.timelapse_rounded,
                    ),
            );

    Widget clearSelectedPeriodButton = AnimatedSizeSwitcher(
      child: selectedDateTimeRange == null
          ? Container(
              key: ValueKey(1),
            )
          : Padding(
              padding: const EdgeInsetsDirectional.only(start: 7),
              child: ButtonIcon(
                key: ValueKey(2),
                onTap: () {
                  setState(() {
                    selectedDateTimeRange = null;
                  });
                },
                icon: appStateSettings["outlinedIcons"]
                    ? Icons.close_outlined
                    : Icons.close_rounded,
                color: Theme.of(context).colorScheme.tertiaryContainer,
                iconColor: Theme.of(context).colorScheme.onTertiaryContainer,
              ),
            ),
    );

    Widget historySettingsButtonAlwaysShow = _buildHistorySettingsButton(
      context,
    );

    Widget historySettingsButton = AnimatedBuilder(
      animation: _tabController.animation!,
      builder: (BuildContext context, Widget? child) {
        return ClipRRect(
          borderRadius: BorderRadiusDirectional.circular(
              getPlatform() == PlatformOS.isIOS ? 10 : 15),
          child: SizeTransition(
            sizeFactor: _tabController.animation!,
            axis: Axis.horizontal,
            child: FadeTransition(
              opacity: _tabController.animation!,
              child: historySettingsButtonAlwaysShow,
            ),
          ),
        );
      },
    );

    Widget selectFiltersButton = _buildFiltersButton(context);

    Widget tabDateFilterSelectorHeader = _buildPeriodAndFilterHeader(
      context,
      selectedTabCurrent,
      selectedTabHistory,
      selectedTabPeriodSelected,
      clearSelectedPeriodButton,
      historySettingsButton,
      selectFiltersButton,
    );

    Widget appliedFilterChipsWidget = _buildAppliedFilterChips(context);

    Widget totalNetContainer = _buildNetTotal(context, walletPks);

    // print(getDateTimeRangeForPassedSearchFilters(
    //     cycleSettingsExtension: "",
    //     selectedDateTimeRange: selectedDateTimeRange));

    List<Widget> currentTabPage = _buildCurrentTab(
      context,
      walletPks,
      selectedTabCurrent,
      totalNetContainer,
    );

    return PopScope(
      canPop: false,
      onPopInvoked: (bool didPop) async {
        if (didPop) return;
        
        if ((globalSelectedID.value[listID] ?? []).length > 0) {
          // Create a new Map copy, modify it, then assign it to value so ValueNotifier detects the change
          Map<String, List<String>> newSelectedID = Map.from(globalSelectedID.value);
          newSelectedID[listID] = [];
          
          // Modify the value property; ValueNotifier triggers notifyListeners automatically
          globalSelectedID.value = newSelectedID;
        } else {
          // Allow pop
          navigatorKey.currentState?.pop();
        }
      },
      child: PageFramework(
        appBarBackgroundColor:
            enableDoubleColumn(context) == true && widget.wallet == null
                ? Theme.of(context).colorScheme.secondaryContainer
                : null,
        appBarBackgroundColorStart:
            enableDoubleColumn(context) == true && widget.wallet == null
                ? Theme.of(context).colorScheme.secondaryContainer
                : null,
        dragDownToDismiss: true,
        dragDownToDismissEnabled:
            enableDoubleColumn(context) && widget.wallet == null ? false : true,
        expandedHeight:
            enableDoubleColumn(context) && widget.wallet == null ? 56 : null,
        backgroundColor: Theme.of(context).colorScheme.background,
        scrollController: _scrollController,
        key: pageState,
        listID: listID,
        floatingActionButton: AnimateFABDelayed(
          fab: AddFAB(
            tooltip: "add-transaction".tr(),
            openPage: AddTransactionPage(
              routesToPopAfterDelete: RoutesToPopAfterDelete.One,
            ),
          ),
        ),
        title:
            widget.wallet == null ? "all-spending".tr() : widget.wallet!.name,
        capitalizeTitle: widget.wallet == null,
        actions: _buildActions(
          context,
          historySettingsButtonAlwaysShow,
          selectFiltersButton,
        ),
        bodyBuilder: (scrollController, scrollPhysics, sliverAppBar) {
          if (widget.wallet == null && enableDoubleColumn(context)) {
            return FullPageDoubleColumnLayout(
              heightOfBanner: 56,
              sliverAppBar: sliverAppBar,
              leftWidget: ScrollbarWrap(
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    SliverToBoxAdapter(child: SizedBox(height: 20)),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: 13),
                        child: Stack(
                          alignment: AlignmentDirectional.center,
                          children: [
                            selectedTabCurrent,
                            selectedTabPeriodSelected(
                              () {
                                selectAllSpendingPeriod(
                                    onlyShowCycleOption: false);
                              },
                            ),
                            PositionedDirectional(
                              end: 0,
                              child: clearSelectedPeriodButton,
                            )
                          ],
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: appliedFilterChipsWidget,
                    ),
                    ...currentTabPage,
                  ],
                ),
              ),
              rightWidget: ScrollbarWrap(
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: SizedBox(height: 20)),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: 13),
                        child: selectedTabHistory,
                      ),
                    ),
                    ...historyTabPage,
                  ],
                ),
              ),
            );
          }
          return Stack(
            children: [
              NestedScrollView(
                controller: _scrollController,
                headerSliverBuilder:
                    (BuildContext contextHeader, bool innerBoxIsScrolled) {
                  return <Widget>[
                    SliverOverlapAbsorber(
                      handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                          contextHeader),
                      sliver: MultiSliver(
                        children: [
                          sliverAppBar,
                          if (widget.wallet != null)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsetsDirectional.symmetric(
                                  horizontal:
                                      getHorizontalPaddingConstrained(context),
                                ),
                                child: Padding(
                                  padding:
                                      const EdgeInsetsDirectional.only(top: 8),
                                  child: totalNetContainer,
                                ),
                              ),
                            ),
                          if (widget.wallet == null)
                            SliverToBoxAdapter(
                                child: tabDateFilterSelectorHeader),
                          if (searchFilters != null && widget.wallet == null)
                            SliverToBoxAdapter(child: appliedFilterChipsWidget),
                        ],
                      ),
                    ),
                  ];
                },
                body: Builder(
                  builder: (contextPageView) {
                    return TabBarView(
                      controller: _tabController,
                      children: [
                        ScrollbarWrap(
                          child: CustomScrollView(
                            slivers: [
                              SliverPinnedOverlapInjector(
                                handle: NestedScrollView
                                    .sliverOverlapAbsorberHandleFor(
                                        contextPageView),
                              ),
                              ...currentTabPage,
                            ],
                          ),
                        ),
                        if (widget.wallet == null)
                          ScrollbarWrap(
                            child: CustomScrollView(
                              slivers: [
                                SliverPinnedOverlapInjector(
                                  handle: NestedScrollView
                                      .sliverOverlapAbsorberHandleFor(
                                          contextPageView),
                                ),
                                ...historyTabPage,
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              // Selected period dropdown switcher
              _buildPeriodSwitcher(context, timeRangeString),
            ],
          );
        },
        selectedTransactionsAppBar: SelectedTransactionsAppBar(
          pageID: listID,
        ),
      ),
    );
  }
}
