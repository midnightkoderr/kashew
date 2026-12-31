part of 'walletDetailsPage.dart';

// The category chart and the graphs of the account page.

class WalletDetailsCategorySelection extends StatefulWidget {
  const WalletDetailsCategorySelection({
    required this.walletPks,
    required this.searchFilters,
    required this.selectedDateTimeRange,
    required this.wallet,
    required this.listID,
    required this.getDateTimeRangeForPassedSearchFilters,
    super.key,
  });

  final List<String>? walletPks;
  final SearchFilters? searchFilters;
  final DateTimeRange? selectedDateTimeRange;
  final TransactionWallet? wallet;
  final String listID;
  final DateTimeRange? Function() getDateTimeRangeForPassedSearchFilters;

  @override
  State<WalletDetailsCategorySelection> createState() =>
      _WalletDetailsCategorySelectionState();
}

class _WalletDetailsCategorySelectionState
    extends State<WalletDetailsCategorySelection> {
  TransactionCategory? selectedCategory;
  bool isIncome = false;

  @override
  Widget build(BuildContext context) {
    return MultiSliver(children: [
      SliverToBoxAdapter(
        child: WalletCategoryPieChart(
          cycleSettingsExtension: "",
          selectedDateTimeRange: widget.selectedDateTimeRange,
          searchFilters: widget.searchFilters,
          isAllSpending: widget.wallet == null,
          walletPks: widget.walletPks,
          onSelectedCategory: (TransactionCategory? category) {
            // pageState.currentState?.scrollTo(500);
            setState(() {
              selectedCategory = category;
            });
            if (category == null) {
              categoryIsSelectedOnAllSpending = false;
            } else {
              categoryIsSelectedOnAllSpending = true;
            }
          },
          onSelectedIncome: (bool isIncome) {
            setState(() {
              this.isIncome = isIncome;
            });
          },
        ),
      ),
      if (selectedCategory != null)
        TransactionEntries(
          enableFutureTransactionsCollapse: false,
          // If the wallet is null, then we show use the spending time period
          widget.wallet == null
              ? getStartDateOfSelectedCustomPeriod("",
                  forcedDateTimeRange: widget.selectedDateTimeRange)
              : null,
          widget.wallet == null
              ? getEndDateOfSelectedCustomPeriod("",
                  forcedDateTimeRange: widget.selectedDateTimeRange)
              : null,
          categoryFks:
              selectedCategory != null ? [selectedCategory!.categoryPk] : [],
          walletFks: widget.walletPks ?? [],
          limit: selectedCategory == null ? 0 : 10,
          listID: widget.listID,
          showNoResults: false,
          // isIncome should be treated like outgoing/incoming
          searchFilters: widget.searchFilters?.copyWith(
            positiveCashFlow: isIncome,
          ),
          useHorizontalPaddingConstrained:
              enableDoubleColumn(context) == false && widget.wallet == null,
        ),
      // Animates the size when a category is deselected
      if (selectedCategory == null) SliverToBoxAdapter(child: SizeOut()),
      SliverToBoxAdapter(
        child: Center(
          child: Padding(
            padding: const EdgeInsetsDirectional.only(top: 8.0),
            child: ViewAllTransactionsButton(
              onPress: () {
                pushRoute(
                  context,
                  TransactionsSearchPage(
                    initialFilters: (widget.searchFilters == null
                            ? SearchFilters()
                            : widget.searchFilters)
                        ?.copyWith(
                      dateTimeRange:
                          widget.getDateTimeRangeForPassedSearchFilters(),
                      walletPks: widget.wallet == null
                          ? null
                          : [widget.wallet?.walletPk ?? ""],
                      categoryPks: selectedCategory?.mainCategoryPk != null
                          ? [selectedCategory!.mainCategoryPk ?? ""]
                          : selectedCategory == null
                              ? null
                              : [selectedCategory!.categoryPk],
                      subcategoryPks: selectedCategory != null &&
                              selectedCategory?.mainCategoryPk != null
                          ? [selectedCategory!.categoryPk]
                          : null,
                      positiveCashFlow:
                          selectedCategory == null ? null : isIncome,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    ]);
  }
}

class WalletCategoryPieChart extends StatefulWidget {
  const WalletCategoryPieChart({
    required this.walletPks,
    required this.onSelectedCategory,
    required this.onSelectedIncome,
    required this.cycleSettingsExtension,
    required this.isAllSpending,
    this.searchFilters,
    this.selectedDateTimeRange,
    super.key,
  });

  final List<String>? walletPks;
  final Function(TransactionCategory?) onSelectedCategory;
  final Function(bool) onSelectedIncome;
  final String cycleSettingsExtension;
  final bool isAllSpending;
  final SearchFilters? searchFilters;
  final DateTimeRange? selectedDateTimeRange;

  @override
  State<WalletCategoryPieChart> createState() => _WalletCategoryPieChartState();
}

class _WalletCategoryPieChartState extends State<WalletCategoryPieChart> {
  TransactionCategory? selectedCategory = null;
  bool isIncome = false;
  GlobalKey<PieChartDisplayState> _pieChartDisplayStateKey = GlobalKey();
  bool showAllSubcategories = appStateSettings["showAllSubcategories"];

  void toggleAllSubcategories() {
    setState(() {
      showAllSubcategories = !showAllSubcategories;
    });
    Future.delayed(Duration(milliseconds: 10), () {
      _pieChartDisplayStateKey.currentState
          ?.setTouchedCategoryPk(selectedCategory?.categoryPk);
    });

    updateSettings("showAllSubcategories", showAllSubcategories,
        updateGlobalState: false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: EdgeInsetsDirectional.symmetric(
              horizontal: getHorizontalPaddingConstrained(
            context,
            enabled: enableDoubleColumn(context) == false ||
                widget.isAllSpending == false,
          )),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 13),
            child: IncomeExpenseTabSelector(
              hasBorderRadius: true,
              onTabChanged: (income) {
                setState(() {
                  isIncome = income;
                  selectedCategory = null;
                });
                _pieChartDisplayStateKey.currentState?.setTouchedIndex(-1);
                widget.onSelectedIncome(income);
                widget.onSelectedCategory(selectedCategory);
              },
              initialTabIsIncome: false,
              incomeLabel: "incoming".tr(),
              expenseLabel: "outgoing".tr(),
            ),
          ),
        ),
        SizedBox(height: 10),
        StreamBuilder<List<CategoryWithTotal>>(
          stream:
              database.watchTotalSpentInEachCategoryInTimeRangeFromCategories(
            allWallets: Provider.of<AllWallets>(context),
            start: DateTime.now(),
            end: DateTime.now(),
            categoryFks: null,
            categoryFksExclude: null,
            budgetTransactionFilters: null,
            memberTransactionFilters: null,
            allTime: true,
            walletPks: widget.walletPks,
            isIncome: isIncome,
            followCustomPeriodCycle: widget.isAllSpending,
            cycleSettingsExtension: widget.cycleSettingsExtension,
            forcedDateTimeRange: widget.selectedDateTimeRange,
            countUnassignedTransactions: true,
            includeAllSubCategories: true,
            searchFilters: widget.searchFilters,
          ),
          builder: (context, snapshot) {
            if (snapshot.hasData) {
              TotalSpentCategoriesSummary s = watchTotalSpentInTimeRangeHelper(
                dataInput: snapshot.data ?? [],
                showAllSubcategories: showAllSubcategories,
                multiplyTotalBy: -1,
              );
              List<Widget> categoryEntries = [];
              double totalSpentPercent = 45 / 360;
              snapshot.data!.asMap().forEach((index, category) {
                categoryEntries.add(
                  CategoryEntry(
                    percentageOffset: totalSpentPercent,
                    useHorizontalPaddingConstrained:
                        enableDoubleColumn(context) == false ||
                            widget.isAllSpending == false,
                    selectedSubCategoryPk: selectedCategory?.categoryPk,
                    expandSubcategories: showAllSubcategories ||
                        category.category.categoryPk ==
                            selectedCategory?.categoryPk ||
                        category.category.categoryPk ==
                            selectedCategory?.mainCategoryPk,
                    subcategoriesWithTotalMap:
                        s.subCategorySpendingIndexedByMainCategoryPk,
                    extraText: isIncome
                        ? "of-income".tr().toLowerCase()
                        : "of-expense".tr().toLowerCase(),
                    category: category.category,
                    totalSpent: s.totalSpent,
                    transactionCount: category.transactionCount,
                    categorySpent: category.total,
                    onTap: (TransactionCategory tappedCategory, _) {
                      if (selectedCategory?.categoryPk ==
                          tappedCategory.categoryPk) {
                        setState(() {
                          selectedCategory = null;
                        });
                        _pieChartDisplayStateKey.currentState
                            ?.setTouchedIndex(-1);
                      } else {
                        if (showAllSubcategories ||
                            tappedCategory.mainCategoryPk == null) {
                          setState(() {
                            selectedCategory = tappedCategory;
                          });
                          _pieChartDisplayStateKey.currentState
                              ?.setTouchedCategoryPk(tappedCategory.categoryPk);
                        } else {
                          // We are tapping a subcategoryEntry and it is not in the pie chart
                          // because showAllSubcategories is false and mainCategoryPk is not null
                          setState(() {
                            selectedCategory = tappedCategory;
                          });
                          _pieChartDisplayStateKey.currentState
                              ?.setTouchedCategoryPk(
                                  tappedCategory.mainCategoryPk);
                        }
                      }
                      widget.onSelectedCategory(selectedCategory);
                    },
                    selected: category.category.categoryPk ==
                            selectedCategory?.mainCategoryPk ||
                        selectedCategory?.categoryPk ==
                            category.category.categoryPk,
                    allSelected: selectedCategory == null,
                    showIncomeExpenseIcons: true,
                    getPercentageAfterText: (double categorySpent) {
                      return categorySpent > 0
                          ? "of-incoming".tr().toLowerCase()
                          : "of-outgoing".tr().toLowerCase();
                    },
                  ),
                );
                if (s.totalSpent != 0)
                  totalSpentPercent += category.total.abs() / s.totalSpent;
              });
              return Column(
                children: [
                  SizedBox(height: 30),
                  PieChartWrapper(
                    pieChartDisplayStateKey: _pieChartDisplayStateKey,
                    data: s.dataFilterUnassignedTransactions,
                    totalSpent: s.totalSpent,
                    setSelectedCategory: (categoryPk, category) async {
                      setState(() {
                        selectedCategory = category;
                      });
                      widget.onSelectedCategory(selectedCategory);
                    },
                  ),
                  PieChartOptions(
                    isIncomeBudget: false,
                    hasSubCategories: s.hasSubCategories,
                    selectedCategory: selectedCategory,
                    onClearSelection: () {
                      setState(() {
                        selectedCategory = null;
                      });
                      _pieChartDisplayStateKey.currentState
                          ?.setTouchedIndex(-1);
                      widget.onSelectedCategory(selectedCategory);
                    },
                    onEditSpendingGoals: null,
                    toggleAllSubCategories: toggleAllSubcategories,
                    showAllSubcategories: showAllSubcategories,
                    useHorizontalPaddingConstrained:
                        enableDoubleColumn(context) == false &&
                            widget.isAllSpending == true,
                  ),
                  ...categoryEntries,
                  SizedBox(height: 10),
                ],
              );
            }
            return SizedBox.shrink();
          },
        ),
      ],
    );
  }
}

class WalletDetailsLineGraph extends StatelessWidget {
  const WalletDetailsLineGraph({
    super.key,
    required this.walletPks,
    required this.followCustomPeriodCycle,
    required this.cycleSettingsExtension,
    this.searchFilters,
    this.selectedDateTimeRange,
  });
  final List<String>? walletPks;
  final bool followCustomPeriodCycle;
  final String cycleSettingsExtension;
  final SearchFilters? searchFilters;
  final DateTimeRange? selectedDateTimeRange;

  @override
  Widget build(BuildContext context) {
    DateTime? customPeriodStartDate = getStartDateOfSelectedCustomPeriod("",
        forcedDateTimeRange: selectedDateTimeRange);
    DateTime? customPeriodEndDate = getEndDateOfSelectedCustomPeriod("",
        forcedDateTimeRange: selectedDateTimeRange);
    return PastSpendingGraph(
      allTimeUpToFirstTransaction: selectedDateTimeRange == null,
      isIncome: null,
      walletPks: walletPks,
      followCustomPeriodCycle: followCustomPeriodCycle,
      cycleSettingsExtension: cycleSettingsExtension,
      forcedDateTimeRange: selectedDateTimeRange,
      // If all spending, earliestDateTime is used
      customStartDate:
          followCustomPeriodCycle == true ? customPeriodStartDate : null,
      customEndDate:
          followCustomPeriodCycle == true ? customPeriodEndDate : null,
      searchFilters: searchFilters,
      hideIfOnlyOneEntry: true,
      // extraLeftPaddingIfSmall:
      //     10, //we want this because the corner has the load more dates button
      builder: (Widget spendingGraph) {
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: 13),
          child: Container(
            margin: EdgeInsetsDirectional.symmetric(horizontal: 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadiusDirectional.all(Radius.circular(15)),
              color: getColor(context, "lightDarkAccentHeavyLight"),
              boxShadow: boxShadowCheck(boxShadowGeneral(context)),
            ),
            child: spendingGraph,
          ),
        );
      },
    );
  }
}

class AllSpendingPastSpendingGraph extends StatefulWidget {
  const AllSpendingPastSpendingGraph({
    required this.searchFilters,
    required this.onEntryTapped,
    required this.selectedDateTimeRange,
    required this.appStateSettingsNetAllSpendingTotal,
    super.key,
  });
  final SearchFilters? searchFilters;
  final Function(DateTimeRange tappedRange, int tappedRangeIndex) onEntryTapped;
  final DateTimeRange? selectedDateTimeRange;
  final bool appStateSettingsNetAllSpendingTotal;

  @override
  State<AllSpendingPastSpendingGraph> createState() =>
      _AllSpendingPastSpendingGraphState();
}

class _AllSpendingPastSpendingGraphState
    extends State<AllSpendingPastSpendingGraph> {
  Stream<List<TotalWithCount?>>? mergedStreamsIncome;
  Stream<List<TotalWithCount?>>? mergedStreamsExpense;
  Stream<List<TotalWithCount?>>? mergedStreamsNet;
  List<DateTimeRange> dateTimeRanges = [];
  int amountLoaded = 8;
  bool amountLoadedPressedOnce = false;
  initState() {
    Future.delayed(Duration.zero, () async {
      loadLines(amountLoaded);
    });
    super.initState();
  }

  @override
  void didUpdateWidget(covariant AllSpendingPastSpendingGraph oldWidget) {
    loadLines(amountLoaded);
    super.didUpdateWidget(oldWidget);
  }

  void loadLines(amountLoaded) async {
    dateTimeRanges = [];
    List<Stream<TotalWithCount?>> watchedStreamsIncome = [];
    List<Stream<TotalWithCount?>> watchedStreamsExpense = [];
    List<Stream<TotalWithCount?>> watchedStreamsNet = [];

    for (int index = 0; index < amountLoaded; index++) {
      DateTime datePast = getCycleDatePastToDetermineBudgetDate("", index);
      DateTimeRange budgetRange =
          getCycleDateTimeRange("", currentDate: datePast);
      dateTimeRanges.add(budgetRange);
      watchedStreamsIncome.add(
        database.watchTotalWithCountOfWallet(
          isIncome: true,
          includeBalanceCorrection: false,
          allWallets: Provider.of<AllWallets>(context, listen: false),
          followCustomPeriodCycle: false,
          cycleSettingsExtension: "",
          searchFilters:
              widget.searchFilters?.copyWith(dateTimeRange: budgetRange),
        ),
      );
      watchedStreamsExpense.add(
        database.watchTotalWithCountOfWallet(
          isIncome: false,
          includeBalanceCorrection: false,
          allWallets: Provider.of<AllWallets>(context, listen: false),
          followCustomPeriodCycle: false,
          cycleSettingsExtension: "",
          searchFilters:
              widget.searchFilters?.copyWith(dateTimeRange: budgetRange),
        ),
      );
      watchedStreamsNet.add(
        database.watchTotalWithCountOfWallet(
          isIncome: null,
          includeBalanceCorrection: true,
          allWallets: Provider.of<AllWallets>(context, listen: false),
          followCustomPeriodCycle: false,
          cycleSettingsExtension: "",
          searchFilters:
              widget.searchFilters?.copyWith(dateTimeRange: budgetRange),
        ),
      );
    }

    setState(() {
      mergedStreamsIncome = StreamZip(watchedStreamsIncome);
      mergedStreamsExpense = StreamZip(watchedStreamsExpense);
      mergedStreamsNet = StreamZip(watchedStreamsNet);
    });
  }

  Widget buildSpendingHistorySummaryContainer({
    required int index,
    required Color containerColor,
    required DateTimeRange budgetRange,
    required double netSpending,
    required double incomeSpending,
    required double expenseSpending,
  }) {
    return FadeIn(
      duration: Duration(milliseconds: 400),
      child: Container(
        decoration: BoxDecoration(
          boxShadow: getPlatform() == PlatformOS.isIOS ||
                  appStateSettings["materialYou"]
              ? []
              : boxShadowCheck(boxShadowGeneral(context)),
        ),
        margin: getPlatform() == PlatformOS.isIOS
            ? EdgeInsetsDirectional.zero
            : EdgeInsetsDirectional.only(
                start: getHorizontalPaddingConstrained(
                      context,
                      enabled: enableDoubleColumn(context) == false,
                    ) +
                    13,
                end: getHorizontalPaddingConstrained(
                      context,
                      enabled: enableDoubleColumn(context) == false,
                    ) +
                    13,
                bottom: 10,
              ),
        child: AddTopAndBottomBorderIfIOS(
          enabled: getPlatform() == PlatformOS.isIOS,
          child: ClipRRect(
            borderRadius: BorderRadiusDirectional.circular(
                getPlatform() == PlatformOS.isIOS ? 0 : 18),
            child: Stack(
              children: [
                Tappable(
                  color: containerColor,
                  onTap: () {
                    widget.onEntryTapped(budgetRange, index);
                  },
                  child: Padding(
                    padding: EdgeInsetsDirectional.symmetric(
                        horizontal: (getPlatform() == PlatformOS.isIOS
                                ? getHorizontalPaddingConstrained(
                                    context,
                                    enabled:
                                        enableDoubleColumn(context) == false,
                                  )
                                : 0) +
                            30,
                        vertical: 15),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.max,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Flexible(
                                    child: TextFont(
                                      text: getPercentBetweenDates(budgetRange,
                                                  DateTime.now()) <=
                                              100
                                          ? "current-period".tr()
                                          : getWordedDateShortMore(
                                              budgetRange.start),
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsetsDirectional.only(
                                      bottom: 2,
                                      start: 5,
                                    ),
                                    child: TextFont(
                                      text: budgetRange.start.year !=
                                              DateTime.now().year
                                          ? budgetRange.start.year.toString()
                                          : "",
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 2),
                              TextFont(
                                text: convertToMoney(
                                  Provider.of<AllWallets>(context),
                                  netSpending,
                                ),
                                fontSize: 16,
                                textAlign: TextAlign.start,
                                fontWeight: FontWeight.bold,
                                textColor:
                                    appStateSettings["netTotalsColorful"] ==
                                            true
                                        ? (netSpending == 0
                                            ? getColor(context, "black")
                                            : netSpending > 0
                                                ? getColor(
                                                    context, "incomeAmount")
                                                : getColor(
                                                    context, "expenseAmount"))
                                        : getColor(context, "black"),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            AmountWithColorAndArrow(
                              showIncomeArrow: true,
                              alwaysShowArrow: true,
                              totalSpent: expenseSpending.abs(),
                              isIncome: false,
                              fontSize: 16,
                              iconSize: 20,
                              iconWidth: 17,
                              textColor: getColor(context, "expenseAmount"),
                              bold: false,
                              countNumber: false,
                            ),
                            SizedBox(height: 3),
                            AmountWithColorAndArrow(
                              showIncomeArrow: true,
                              alwaysShowArrow: true,
                              totalSpent: incomeSpending.abs(),
                              isIncome: true,
                              fontSize: 16,
                              iconSize: 20,
                              iconWidth: 17,
                              textColor: getColor(context, "incomeAmount"),
                              bold: false,
                              countNumber: false,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (getPlatform() != PlatformOS.isIOS)
                  PositionedDirectional(
                    top: 0,
                    bottom: 0,
                    child: AnimatedExpanded(
                      expand: widget.selectedDateTimeRange == budgetRange,
                      axis: Axis.horizontal,
                      child: Container(
                        width: 5,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget setupStreamBuilders(
    Widget builder({
      required double totalNetBefore,
      required double totalIncomeBefore,
      required double totalExpenseBefore,
      required List<TotalWithCount?> netData,
      required List<TotalWithCount?> incomeData,
      required List<TotalWithCount?> expenseData,
    }),
  ) {
    if (mergedStreamsIncome == null && mergedStreamsExpense == null)
      return SliverToBoxAdapter(child: SizedBox.shrink());
    return StreamBuilder<double?>(
      stream: database.watchTotalNetBeforeStartDate(
        searchFilters: widget.searchFilters
            ?.copyWith(forceSetDateTimeRange: true, dateTimeRange: null),
        allWallets: Provider.of<AllWallets>(context, listen: true),
        startDate:
            nullIfIndexOutOfRange(dateTimeRanges, dateTimeRanges.length - 1)
                    ?.start ??
                DateTime.now(),
        isIncome: false,
      ),
      builder: (context, snapshotTotalExpenseBefore) {
        return StreamBuilder<double?>(
          stream: database.watchTotalNetBeforeStartDate(
            searchFilters: widget.searchFilters
                ?.copyWith(forceSetDateTimeRange: true, dateTimeRange: null),
            allWallets: Provider.of<AllWallets>(context, listen: true),
            startDate:
                nullIfIndexOutOfRange(dateTimeRanges, dateTimeRanges.length - 1)
                        ?.start ??
                    DateTime.now(),
            isIncome: true,
          ),
          builder: (context, snapshotTotalIncomeBefore) {
            double totalNetBefore = (snapshotTotalIncomeBefore.data ?? 0) +
                (snapshotTotalExpenseBefore.data ?? 0);
            double totalIncomeBefore = snapshotTotalIncomeBefore.data ?? 0;
            double totalExpenseBefore = snapshotTotalExpenseBefore.data ?? 0;
            return StreamBuilder<List<TotalWithCount?>>(
              stream: mergedStreamsNet,
              builder: (context, snapshotNet) {
                List<TotalWithCount?> netData = snapshotNet.data ?? [];
                return StreamBuilder<List<TotalWithCount?>>(
                  stream: mergedStreamsIncome,
                  builder: (context, snapshotIncome) {
                    List<TotalWithCount?> incomeData =
                        snapshotIncome.data ?? [];
                    return StreamBuilder<List<TotalWithCount?>>(
                      stream: mergedStreamsExpense,
                      builder: (context, snapshotExpense) {
                        List<TotalWithCount?> expenseData =
                            snapshotExpense.data ?? [];
                        if (expenseData.length <= 0 && incomeData.length <= 0)
                          return SliverToBoxAdapter(
                            child: SizedBox.shrink(),
                          );
                        return builder(
                          totalNetBefore: totalNetBefore,
                          totalIncomeBefore: totalIncomeBefore,
                          totalExpenseBefore: totalExpenseBefore,
                          netData: netData,
                          incomeData: incomeData,
                          expenseData: expenseData,
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return setupStreamBuilders((
        {required expenseData,
        required incomeData,
        required netData,
        required totalExpenseBefore,
        required totalIncomeBefore,
        required totalNetBefore}) {
      double minimumYValue = 0.00000000001;
      List<List<FlSpot>> allSpots = [];
      if (widget.appStateSettingsNetAllSpendingTotal) {
        List<FlSpot> spots = [];
        double total = totalNetBefore;
        for (int i = netData.length - 1; i >= 0; i--) {
          double netSpending = (nullIfIndexOutOfRange(netData, i) ??
                  TotalWithCount(total: 0, count: 0))
              .total;

          total = total + netSpending;
          spots.add(FlSpot(
            netData.length - 1 - i.toDouble(),
            (total).abs() == 0 ? minimumYValue : total,
          ));
        }
        allSpots.add(spots);
      } else {
        List<FlSpot> spots = [];

        if ((expenseData.every((item) => item?.total == 0.0)) == false) {
          if (expenseData.toSet().length > 1) {
            for (int i = expenseData.length - 1; i >= 0; i--) {
              double expenseSpending = (nullIfIndexOutOfRange(expenseData, i) ??
                      TotalWithCount(total: 0, count: 0))
                  .total;

              spots.add(FlSpot(
                expenseData.length - 1 - i.toDouble(),
                expenseSpending.abs() == 0
                    ? minimumYValue
                    : expenseSpending.abs(),
              ));
            }
            allSpots.add(spots);
          }
        }

        if ((incomeData.every((item) => item?.total == 0.0)) == false) {
          spots = [];
          for (int i = incomeData.length - 1; i >= 0; i--) {
            if (incomeData[i] == null) continue;
            double incomeSpending = (nullIfIndexOutOfRange(incomeData, i) ??
                    TotalWithCount(total: 0, count: 0))
                .total;
            spots.add(FlSpot(
              incomeData.length - 1 - i.toDouble(),
              incomeSpending.abs() == 0 ? minimumYValue : incomeSpending.abs(),
            ));
          }
          allSpots.add(spots);
        }
      }

      return SliverStickyHeader(
        header: Transform.translate(
          offset: Offset(0, -1),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                color: Theme.of(context).colorScheme.background,
                child: Stack(
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                          vertical: 7, horizontal: 0),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(end: 5),
                        child: ClipRRect(
                          child: BudgetHistoryLineGraph(
                            forceMinYIfPositive:
                                widget.appStateSettingsNetAllSpendingTotal
                                    ? null
                                    : 0,
                            showDateOnHover: true,
                            onTouchedIndex: (index) {},
                            color: dynamicPastel(
                              context,
                              Theme.of(context).colorScheme.primary,
                              amountLight: 0.4,
                              amountDark: 0.2,
                            ),
                            dateRanges: dateTimeRanges,
                            lineColors: allSpots.length > 1
                                ? [
                                    getColor(context, "expenseAmount"),
                                    getColor(context, "incomeAmount"),
                                  ]
                                : null,
                            spots: allSpots,
                            horizontalLineAt: null,
                            budget: getCustomCycleTempBudget(""),
                            extraCategorySpots: {},
                            categoriesMapped: {},
                            loadAllEvenIfZero: amountLoadedPressedOnce,
                            setNoPastRegionsAreZero: (bool value) {
                              amountLoadedPressedOnce = true;
                            },
                          ),
                        ),
                      ),
                    ),
                    LoadMorePeriodsButton(
                      onPressed: () {
                        if (amountLoadedPressedOnce == false) {
                          setState(() {
                            amountLoadedPressedOnce = true;
                          });
                        } else {
                          int amountMoreToLoad =
                              getIsFullScreen(context) == false ? 3 : 5;
                          loadLines(amountLoaded + amountMoreToLoad);
                          setState(() {
                            amountLoaded = amountLoaded + amountMoreToLoad;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
              Transform.translate(
                offset: Offset(0, -1),
                child: Container(
                  height: 12,
                  foregroundDecoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Theme.of(context).colorScheme.background,
                        Theme.of(context)
                            .colorScheme
                            .background
                            .withOpacity(0.0),
                      ],
                      begin: AlignmentDirectional.topCenter,
                      end: AlignmentDirectional.bottomCenter,
                      stops: [0.1, 1],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        sliver: MultiSliver(
          children: [
            Builder(builder: (context) {
              double currentTotalNetSpending =
                  totalExpenseBefore + totalIncomeBefore;
              double currentTotalNetIncome = totalIncomeBefore;
              double currentTotalNetExpense = totalExpenseBefore;
              List<double> totalNetPoints = [];
              List<double> totalIncomePoints = [];
              List<double> totalExpensePoints = [];
              for (int i = amountLoaded - 1; i >= 0; i--) {
                double expenseSpending =
                    (nullIfIndexOutOfRange(expenseData, i) ??
                            TotalWithCount(total: 0, count: 0))
                        .total;
                double incomeSpending = (nullIfIndexOutOfRange(incomeData, i) ??
                        TotalWithCount(total: 0, count: 0))
                    .total;

                double netSpending = (nullIfIndexOutOfRange(netData, i) ??
                        TotalWithCount(total: 0, count: 0))
                    .total;

                if (widget.appStateSettingsNetAllSpendingTotal) {
                  currentTotalNetSpending += netSpending;
                  currentTotalNetIncome += incomeSpending;
                  currentTotalNetExpense += expenseSpending;
                } else {
                  currentTotalNetSpending = netSpending;
                  currentTotalNetIncome = incomeSpending;
                  currentTotalNetExpense = expenseSpending;
                }

                totalNetPoints.add(currentTotalNetSpending);
                totalIncomePoints.add(currentTotalNetIncome);
                totalExpensePoints.add(currentTotalNetExpense);
              }

              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (BuildContext context, int index) {
                    DateTime datePast = getDatePastToDetermineBudgetDate(
                        index, getCustomCycleTempBudget(""));
                    DateTimeRange budgetRange =
                        getCycleDateTimeRange("", currentDate: datePast);
                    Color containerColor = getPlatform() == PlatformOS.isIOS
                        ? widget.selectedDateTimeRange == budgetRange
                            ? Theme.of(context)
                                .colorScheme
                                .secondaryContainer
                                .withOpacity(0.3)
                            : Colors.transparent
                        : getColor(context, "standardContainerColor");

                    return buildSpendingHistorySummaryContainer(
                      index: index,
                      containerColor: containerColor,
                      budgetRange: budgetRange,
                      netSpending:
                          totalNetPoints[totalNetPoints.length - 1 - index],
                      incomeSpending: totalIncomePoints[
                          totalIncomePoints.length - 1 - index],
                      expenseSpending: totalExpensePoints[
                          totalExpensePoints.length - 1 - index],
                    );
                  },
                  childCount: amountLoaded,
                ),
              );
            }),
            SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    bottom: 45,
                    top: getPlatform() == PlatformOS.isIOS ? 10 : 0,
                  ),
                  child: LowKeyButton(
                    onTap: () {
                      if (amountLoadedPressedOnce == false) {
                        setState(() {
                          amountLoadedPressedOnce = true;
                        });
                      } else {
                        int amountMoreToLoad =
                            getIsFullScreen(context) == false ? 3 : 5;
                        loadLines(amountLoaded + amountMoreToLoad);
                        setState(() {
                          amountLoaded = amountLoaded + amountMoreToLoad;
                        });
                      }
                    },
                    text: "view-more".tr(),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}
