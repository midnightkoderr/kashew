import 'package:budget/functions.dart';
import 'package:budget/pages/addBudgetPage.dart';
import 'package:budget/pages/homePage/homePageLineGraph.dart';
import 'package:budget/pages/objectivesListPage.dart';
import 'package:budget/pages/transactionFilters.dart';
import 'package:budget/struct/creditCards.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/periodCyclePicker.dart';
import 'package:budget/widgets/walletEntry.dart';
import 'package:async/async.dart';
import 'dart:async';
import 'package:drift/drift.dart';
export 'platform/shared.dart';
import 'dart:convert';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:flutter/foundation.dart';
import 'schema_versions.dart';
import 'package:flutter/material.dart' show DateTimeRange;
import 'package:budget/pages/activityPage.dart';

import 'package:flutter/material.dart' show RangeValues;
part 'tables.g.dart';
part 'associatedTitleQueries.dart';
part 'batchWrites.dart';
part 'budgetQueries.dart';
part 'categoryLimitQueries.dart';
part 'categoryQueries.dart';
part 'deleteLogQueries.dart';
part 'migrations.dart';
part 'objectiveQueries.dart';
part 'totalQueries.dart';
part 'transactionFilterQueries.dart';
part 'transactionQueries.dart';
part 'walletQueries.dart';

int schemaVersionGlobal = 47;

// To update and migrate the database, check the README

// Character Limits
const int NAME_LIMIT = 250;
const int NOTE_LIMIT = 500;
const int COLOUR_LIMIT = 50;

// Query Constants
const int DEFAULT_LIMIT = 100000;
const int DEFAULT_OFFSET = 0;

enum BudgetReoccurence { custom, daily, weekly, monthly, yearly }

enum TransactionSpecialType {
  upcoming,
  subscription,
  repetitive,
  credit, //lent, withdraw, owed
  debt, //borrowed, deposit, owe
  // Money returned to an account (e.g. a purchase refund). It adds to the account
  // balance (income == true) and is netted against expenses in spending totals,
  // never counted as income. See isExpenseSide / isIncomeSide.
  // Must stay last: types are stored by index.
  refund,
}

enum ObjectiveType {
  goal,
  loan, //income==true ? lent (loan) : borrowed
}

enum SharedOwnerMember {
  owner,
  member,
}

enum ExpenseIncome {
  income,
  expense,
}

enum PaidStatus {
  paid,
  notPaid,
  skipped,
}

// You should explain what each one does to the user in ViewBudgetTransactionFilterInfo
// Implement the default and behavior here: onlyShowIfFollowsFilters
// Also add the default to the onboarding page budget creation: OnBoardingPageBodyState
enum BudgetTransactionFilters {
  addedToOtherBudget,
  sharedToOtherBudget,
  includeIncome, //disabled by default (as set by the function below: isFilterSelectedWithDefaults -> offByDefault)
  includeDebtAndCredit, //disabled by default (as set by the function below:isFilterSelectedWithDefaults ->  offByDefault)
  addedToObjective,
  defaultBudgetTransactionFilters, //if default is in the list, use the default behavior
  includeBalanceCorrection, //disabled by default
}

enum HomePageWidgetDisplay {
  WalletSwitcher,
  WalletList,
  NetWorth,
  AllSpendingSummary, //Income/Expense homescreen
  PieChart,
  CategorySpendingList,
}

List<HomePageWidgetDisplay> defaultWalletHomePageWidgetDisplay = [
  HomePageWidgetDisplay.WalletSwitcher,
  HomePageWidgetDisplay.WalletList,
];

bool isFilterSelectedWithDefaults(
    List<BudgetTransactionFilters>? filters, BudgetTransactionFilters filter) {
  if (filters == null) return true;

  List<BudgetTransactionFilters> offByDefault = [
    BudgetTransactionFilters.includeIncome,
    BudgetTransactionFilters.includeDebtAndCredit,
    BudgetTransactionFilters.includeBalanceCorrection,
  ];

  if (filters
      .contains(BudgetTransactionFilters.defaultBudgetTransactionFilters)) {
    if (offByDefault.contains(filter)) {
      return false;
    }
    return true;
  } else {
    return filters.contains(filter);
  }
}

enum ThemeSetting { dark, light }

enum MethodAdded {
  email,
  shared,
  csv,
  preview,
  appLink,
}

enum SharedStatus { waiting, shared, error }

class IntListInColumnConverter extends TypeConverter<List<int>, String> {
  const IntListInColumnConverter();
  @override
  List<int> fromSql(String string_from_db) {
    return new List<int>.from(json.decode(string_from_db));
  }

  @override
  String toSql(List<int> ints) {
    return json.encode(ints);
  }
}

class BudgetTransactionFiltersListInColumnConverter
    extends TypeConverter<List<BudgetTransactionFilters>, String> {
  const BudgetTransactionFiltersListInColumnConverter();
  @override
  List<BudgetTransactionFilters> fromSql(String string_from_db) {
    List<int> ints = List<int>.from(json.decode(string_from_db));
    List<BudgetTransactionFilters> filters = ints
        .where((i) => i >= 0 && i < BudgetTransactionFilters.values.length)
        .map((i) => BudgetTransactionFilters.values[i])
        .toList();
    return filters;
  }

  @override
  String toSql(List<BudgetTransactionFilters> filters) {
    List<int> ints = filters.map((filter) => filter.index).toList();
    return json.encode(ints);
  }
}

class HomePageWidgetDisplayListInColumnConverter
    extends TypeConverter<List<HomePageWidgetDisplay>, String> {
  const HomePageWidgetDisplayListInColumnConverter();
  @override
  List<HomePageWidgetDisplay> fromSql(String string_from_db) {
    List<int> ints = List<int>.from(json.decode(string_from_db));
    List<HomePageWidgetDisplay> widgetDisplays = ints
        .where((i) => i >= 0 && i < HomePageWidgetDisplay.values.length)
        .map((i) => HomePageWidgetDisplay.values[i])
        .toList();
    return widgetDisplays;
  }

  @override
  String toSql(List<HomePageWidgetDisplay> filters) {
    List<int> ints = filters.map((filter) => filter.index).toList();
    return json.encode(ints);
  }
}

class StringListInColumnConverter extends TypeConverter<List<String>, String> {
  const StringListInColumnConverter();
  @override
  List<String> fromSql(String string_from_db) {
    List<dynamic> dynamicList = List<dynamic>.from(json.decode(string_from_db));
    List<String> stringList =
        dynamicList.map((dynamic item) => item.toString()).toList();
    return stringList;
  }

  @override
  String toSql(List<String> strings) {
    return json.encode(strings);
  }
}

class DoubleListInColumnConverter extends TypeConverter<List<double>, String> {
  const DoubleListInColumnConverter();
  @override
  List<double> fromSql(String string_from_db) {
    return new List<double>.from(json.decode(string_from_db));
  }

  @override
  String toSql(List<double> doubles) {
    return json.encode(doubles);
  }
}

enum DeleteLogType {
  TransactionWallet,
  TransactionCategory,
  Budget,
  CategoryBudgetLimit,
  Transaction,
  TransactionAssociatedTitle,
  ScannerTemplate,
  Objective,
  Unused, // Was for the scanner template, but is now unused
}

enum UpdateLogType {
  TransactionWallet,
  TransactionCategory,
  Budget,
  CategoryBudgetLimit,
  Transaction,
  TransactionAssociatedTitle,
  ScannerTemplate,
  Objective,
  Unused, // Was for the scanner template, but is now unused
}

@DataClassName('DeleteLog')
class DeleteLogs extends Table {
  TextColumn get deleteLogPk => text().clientDefault(() => uuid.v4())();
  TextColumn get entryPk => text()();
  IntColumn get type => intEnum<DeleteLogType>()();
  DateTimeColumn get dateTimeModified =>
      dateTime().withDefault(Constant(DateTime.now()))();

  @override
  Set<Column> get primaryKey => {deleteLogPk};
}

@DataClassName('TransactionWallet')
class Wallets extends Table {
  TextColumn get walletPk => text().clientDefault(() => uuid.v4())();
  TextColumn get name => text().withLength(max: NAME_LIMIT)();
  TextColumn get colour => text().withLength(max: COLOUR_LIMIT).nullable()();
  TextColumn get iconName => text().nullable()(); // Money symbol
  DateTimeColumn get dateCreated =>
      dateTime().clientDefault(() => new DateTime.now())();
  DateTimeColumn get dateTimeModified =>
      dateTime().withDefault(Constant(DateTime.now())).nullable()();
  IntColumn get order => integer()();
  TextColumn get currency => text().nullable()();
  TextColumn get currencyFormat => text().nullable()();
  IntColumn get decimals => integer().withDefault(Constant(2))();
  TextColumn get homePageWidgetDisplay => text()
      .nullable()
      .withDefault(const Constant(null))
      .map(const HomePageWidgetDisplayListInColumnConverter())();
  // A credit card: spending makes the balance negative, which is what is owed
  BoolColumn get isCredit => boolean().withDefault(const Constant(false))();
  // In the currency of the account. null: no limit was entered
  RealColumn get creditLimit => real().nullable()();

  @override
  Set<Column> get primaryKey => {walletPk};
}

@DataClassName('Transaction')
class Transactions extends Table {
  TextColumn get transactionPk => text().clientDefault(() => uuid.v4())();
  TextColumn get pairedTransactionFk => text()
      .references(Transactions, #transactionPk)
      .withDefault(const Constant(null))
      .nullable()();
  TextColumn get name => text().withLength(max: NAME_LIMIT)();
  RealColumn get amount => real()();
  TextColumn get note => text().withLength(max: NOTE_LIMIT)();
  TextColumn get categoryFk => text().references(Categories, #categoryPk)();
  TextColumn get subCategoryFk => text()
      .references(Categories, #categoryPk)
      .withDefault(const Constant(null))
      .nullable()();
  TextColumn get walletFk =>
      text().references(Wallets, #walletPk).withDefault(const Constant("0"))();
  // TextColumn get labelFks =>
  //     text().map(const IntListInColumnConverter()).nullable()();
  DateTimeColumn get dateCreated =>
      dateTime().clientDefault(() => new DateTime.now())();
  // DateTimeColumn get dateTimeCreated =>
  //     dateTime().withDefault(Constant(DateTime.now())).nullable()();
  DateTimeColumn get dateTimeModified =>
      dateTime().withDefault(Constant(DateTime.now())).nullable()();
  // The original date the transaction was due. When a transaction is paid, the date gets set to the current time
  // This stores the original date it was supposed to be due on.
  DateTimeColumn get originalDateDue =>
      dateTime().withDefault(Constant(DateTime.now())).nullable()();
  BoolColumn get income => boolean().withDefault(const Constant(false))();
  // Subscriptions and Repetitive payments
  IntColumn get periodLength => integer().nullable()();
  IntColumn get reoccurrence => intEnum<BudgetReoccurence>().nullable()();
  DateTimeColumn get endDate => dateTime().nullable()();
  BoolColumn get upcomingTransactionNotification =>
      boolean().withDefault(const Constant(true)).nullable()();
  IntColumn get type => intEnum<TransactionSpecialType>().nullable()();
  // For credit and debts, paid will be true initially, then false when it is received/paid
  // this is the opposite of what is expected - but taht's because we only want it to count for the totals
  // until it is recieved/paid off resulting in a net of 0
  BoolColumn get paid => boolean().withDefault(const Constant(false))();
  // If user sets to paid and then un pays it will not create a new transaction
  BoolColumn get createdAnotherFutureTransaction =>
      boolean().withDefault(const Constant(false)).nullable()();
  BoolColumn get skipPaid => boolean().withDefault(const Constant(false))();
  // methodAdded will be shared if downloaded from shared server
  IntColumn get methodAdded => intEnum<MethodAdded>().nullable()();
  // Attributes to configure sharing of transactions:
  // Note: a transaction has not been published until methodAdded is shared and sharedKey is not null
  TextColumn get transactionOwnerEmail => text().nullable()();
  TextColumn get transactionOriginalOwnerEmail => text().nullable()();
  TextColumn get sharedKey => text().nullable()();
  TextColumn get sharedOldKey => text()
      .nullable()(); // when a transaction removed shared, this will be sharedKey
  IntColumn get sharedStatus => intEnum<SharedStatus>().nullable()();
  DateTimeColumn get sharedDateUpdated => dateTime().nullable()();
  // the budget this transaction belongs to
  TextColumn get sharedReferenceBudgetPk => text().nullable()();
  TextColumn get objectiveFk =>
      text().references(Objectives, #objectivePk).nullable()();
  TextColumn get objectiveLoanFk =>
      text().references(Objectives, #objectivePk).nullable()();
  TextColumn get budgetFksExclude =>
      text().map(const StringListInColumnConverter()).nullable()();

  @override
  Set<Column> get primaryKey => {transactionPk};
}

@DataClassName('TransactionCategory')
class Categories extends Table {
  TextColumn get categoryPk => text().clientDefault(() => uuid.v4())();
  TextColumn get name => text().withLength(max: NAME_LIMIT)();
  TextColumn get colour => text().withLength(max: COLOUR_LIMIT).nullable()();
  TextColumn get iconName => text().nullable()();
  TextColumn get emojiIconName => text().nullable()();
  DateTimeColumn get dateCreated =>
      dateTime().clientDefault(() => new DateTime.now())();
  DateTimeColumn get dateTimeModified =>
      dateTime().withDefault(Constant(DateTime.now())).nullable()();
  IntColumn get order => integer()();
  BoolColumn get income => boolean().withDefault(const Constant(false))();
  IntColumn get methodAdded => intEnum<MethodAdded>().nullable()();
  // If mainCategoryPk is null, it is a main category and can have sub categories
  // If mainCategoryPk is NOT null, it is a subcategory
  TextColumn get mainCategoryPk => text()
      .references(Categories, #categoryPk)
      .withDefault(const Constant(null))
      .nullable()();

  // Attributes to configure sharing of transactions:
  // sharedKey will have the key referencing the entry in the firebase database, if this is null, it is not shared
  // TextColumn get sharedKey => text().nullable()();
  // IntColumn get sharedOwnerMember => intEnum<SharedOwnerMember>().nullable()();
  // DateTimeColumn get sharedDateUpdated => dateTime().nullable()();
  // TextColumn get sharedMembers =>
  //     text().map(const StringListInColumnConverter()).nullable()();

  @override
  Set<Column> get primaryKey => {categoryPk};
}

@DataClassName('CategoryBudgetLimit')
class CategoryBudgetLimits extends Table {
  TextColumn get categoryLimitPk => text().clientDefault(() => uuid.v4())();
  TextColumn get categoryFk => text().references(Categories, #categoryPk)();
  TextColumn get budgetFk => text().references(Budgets, #budgetPk)();
  RealColumn get amount => real()();
  DateTimeColumn get dateTimeModified =>
      dateTime().withDefault(Constant(DateTime.now())).nullable()();
  TextColumn get walletFk =>
      text().references(Wallets, #walletPk).withDefault(const Constant("0"))();

  @override
  Set<Column> get primaryKey => {categoryLimitPk};
}

//If a title is in a smart label, automatically choose this category
// For e.g. for Food category
// smartLabels = ["apple", "pear"]
// Then when user sets title to pineapple, it will set the category to Food. Because "apple" is in "pineapple".
@DataClassName('TransactionAssociatedTitle')
class AssociatedTitles extends Table {
  TextColumn get associatedTitlePk => text().clientDefault(() => uuid.v4())();
  TextColumn get categoryFk => text().references(Categories, #categoryPk)();
  TextColumn get title => text().withLength(max: NAME_LIMIT)();
  DateTimeColumn get dateCreated =>
      dateTime().clientDefault(() => new DateTime.now())();
  DateTimeColumn get dateTimeModified =>
      dateTime().withDefault(Constant(DateTime.now())).nullable()();
  IntColumn get order => integer()();
  BoolColumn get isExactMatch => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {associatedTitlePk};
}

// @DataClassName('TransactionLabel')
// class Labels extends Table {
//   IntColumn get label_pk => integer().autoIncrement()();
//   TextColumn get name => text().withLength(max: NAME_LIMIT)();
//   IntColumn get categoryFk => integer().references(Categories, #categoryPk)();
//   DateTimeColumn get dateCreated =>
//       dateTime().clientDefault(() => new DateTime.now())();
//   DateTimeColumn get dateTimeModified =>
//       dateTime().withDefault(Constant(DateTime.now())).nullable()();
//   IntColumn get order => integer()();
// }

@DataClassName('Budget')
class Budgets extends Table {
  TextColumn get budgetPk => text().clientDefault(() => uuid.v4())();
  TextColumn get name => text().withLength(max: NAME_LIMIT)();
  RealColumn get amount => real()();
  TextColumn get colour => text()
      .withLength(max: COLOUR_LIMIT)
      .nullable()(); // if null we are using the themes color
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get endDate => dateTime()();
  TextColumn get walletFks =>
      text().map(const StringListInColumnConverter()).nullable()();
  TextColumn get categoryFks =>
      text().map(const StringListInColumnConverter()).nullable()();
  TextColumn get categoryFksExclude =>
      text().map(const StringListInColumnConverter()).nullable()();
  // BoolColumn get allCategoryFks => boolean()();
  BoolColumn get income => boolean().withDefault(const Constant(false))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  BoolColumn get addedTransactionsOnly =>
      boolean().withDefault(const Constant(false))();
  IntColumn get periodLength => integer()();
  IntColumn get reoccurrence => intEnum<BudgetReoccurence>().nullable()();
  DateTimeColumn get dateCreated =>
      dateTime().clientDefault(() => new DateTime.now())();
  DateTimeColumn get dateTimeModified =>
      dateTime().withDefault(Constant(DateTime.now())).nullable()();
  BoolColumn get pinned => boolean().withDefault(const Constant(false))();
  IntColumn get order => integer()();
  TextColumn get walletFk =>
      text().references(Wallets, #walletPk).withDefault(const Constant("0"))();
  TextColumn get budgetTransactionFilters => text()
      .nullable()
      .withDefault(const Constant(null))
      .map(const BudgetTransactionFiltersListInColumnConverter())();
  TextColumn get memberTransactionFilters => text()
      .nullable()
      .withDefault(const Constant(null))
      .map(const StringListInColumnConverter())();
  // Attributes to configure sharing of transactions:
  // sharedKey will have the key referencing the entry in the firebase database, if this is null, it is not shared
  TextColumn get sharedKey => text().nullable()();
  IntColumn get sharedOwnerMember => intEnum<SharedOwnerMember>().nullable()();
  DateTimeColumn get sharedDateUpdated => dateTime().nullable()();
  TextColumn get sharedMembers =>
      text().map(const StringListInColumnConverter()).nullable()();
  TextColumn get sharedAllMembersEver =>
      text().map(const StringListInColumnConverter()).nullable()();
  BoolColumn get isAbsoluteSpendingLimit =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {budgetPk};
}
// Server entry

@DataClassName('AppSetting')
class AppSettings extends Table {
  // We can keep it as an IntColumn, there will only ever be one entry at id 0
  IntColumn get settingsPk => integer().autoIncrement()();
  TextColumn get settingsJSON =>
      text()(); // This is the JSON stored as a string for shared prefs 'userSettings'
  DateTimeColumn get dateUpdated =>
      dateTime().clientDefault(() => new DateTime.now())();
}

@DataClassName('ScannerTemplate')
class ScannerTemplates extends Table {
  TextColumn get scannerTemplatePk => text().clientDefault(() => uuid.v4())();
  DateTimeColumn get dateCreated =>
      dateTime().clientDefault(() => new DateTime.now())();
  DateTimeColumn get dateTimeModified =>
      dateTime().withDefault(Constant(DateTime.now())).nullable()();
  TextColumn get templateName => text().withLength(max: NAME_LIMIT)();
  TextColumn get contains => text().withLength(max: NAME_LIMIT)();
  TextColumn get titleTransactionBefore => text().withLength(max: NAME_LIMIT)();
  TextColumn get titleTransactionAfter => text().withLength(max: NAME_LIMIT)();
  TextColumn get amountTransactionBefore =>
      text().withLength(max: NAME_LIMIT)();
  TextColumn get amountTransactionAfter => text().withLength(max: NAME_LIMIT)();
  TextColumn get defaultCategoryFk =>
      text().references(Categories, #categoryPk)();
  TextColumn get walletFk =>
      text().references(Wallets, #walletPk).withDefault(const Constant("0"))();
  // TODO: if it contains certain keyword ignore these emails
  BoolColumn get ignore => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {scannerTemplatePk};
}

// Objective, savings jars, payment goals, installments, targets etc.
@DataClassName('Objective')
class Objectives extends Table {
  TextColumn get objectivePk => text().clientDefault(() => uuid.v4())();
  IntColumn get type => intEnum<ObjectiveType>().withDefault(Constant(0))();
  TextColumn get name => text().withLength(max: NAME_LIMIT)();
  RealColumn get amount => real()();
  IntColumn get order => integer()();
  TextColumn get colour => text()
      .withLength(max: COLOUR_LIMIT)
      .nullable()(); // if null we are using the themes color
  DateTimeColumn get dateCreated =>
      dateTime().clientDefault(() => new DateTime.now())();
  DateTimeColumn get endDate => dateTime().nullable()();
  DateTimeColumn get dateTimeModified =>
      dateTime().withDefault(Constant(DateTime.now())).nullable()();
  TextColumn get iconName => text().nullable()();
  TextColumn get emojiIconName => text().nullable()();
  BoolColumn get income => boolean().withDefault(const Constant(false))();
  BoolColumn get pinned => boolean().withDefault(const Constant(true))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  TextColumn get walletFk =>
      text().references(Wallets, #walletPk).withDefault(const Constant("0"))();

  @override
  Set<Column> get primaryKey => {objectivePk};
}

class TransactionWithCategory {
  final TransactionCategory category;
  final Transaction transaction;
  final TransactionWallet? wallet;
  final Budget? budget;
  final Objective? objective;
  final TransactionCategory? subCategory;
  final Objective? objectiveLoan;
  TransactionWithCategory({
    required this.category,
    required this.transaction,
    this.wallet,
    this.budget,
    this.objective,
    this.subCategory,
    required this.objectiveLoan,
  });
}

class TransactionActivityLog {
  final DateTime dateTime;
  final Transaction? transaction;
  final TransactionWithCategory? transactionWithCategory;
  final DeleteLog? deleteLog;

  TransactionActivityLog({
    required this.dateTime,
    required this.transaction,
    this.transactionWithCategory,
    this.deleteLog,
  });
}

class CategoryWithDetails {
  final TransactionCategory category;
  final int? numberTransactions;
  CategoryWithDetails({
    required this.category,
    this.numberTransactions,
  });
}

class WalletWithDetails {
  final TransactionWallet wallet;
  final double? totalSpent;
  final int? numberTransactions;
  WalletWithDetails({
    required this.wallet,
    this.totalSpent,
    this.numberTransactions,
  });
}

class AllWallets {
  final List<TransactionWallet> list;
  final Map<String, TransactionWallet> indexedByPk;
  AllWallets({required this.list, required this.indexedByPk});

  bool allContainSameCurrency() {
    if (list.isEmpty) {
      return false;
    }
    final String? firstCurrency = list.first.currency;
    return list.every((wallet) => wallet.currency == firstCurrency);
  }

  bool containsMultipleAccountsWithSameCurrency() {
    if (list.isEmpty) {
      return false;
    }

    final Set<String> uniqueCurrencies = {};

    for (TransactionWallet wallet in list) {
      final String? currency = wallet.currency;

      if (uniqueCurrencies.contains(currency)) {
        return true;
      } else {
        uniqueCurrencies.add(currency!);
      }
    }

    return false;
  }
}

class SelectedWalletPk with ChangeNotifier {
  String selectedWalletPk;
  SelectedWalletPk({required this.selectedWalletPk});
}

class CategoryWithTotal {
  final TransactionCategory category;
  final CategoryBudgetLimit? categoryBudgetLimit;
  final double total;
  final int transactionCount;

  CategoryWithTotal({
    required this.category,
    required this.total,
    this.transactionCount = 0,
    this.categoryBudgetLimit,
  });

  @override
  String toString() {
    return 'CategoryWithTotal {'
        'category: ${category.name}, '
        'total: $total, '
        '}';
  }

  CategoryWithTotal copyWith({
    TransactionCategory? category,
    CategoryBudgetLimit? categoryBudgetLimit,
    double? total,
    int? transactionCount,
  }) {
    return CategoryWithTotal(
      category: category ?? this.category,
      categoryBudgetLimit: categoryBudgetLimit ?? this.categoryBudgetLimit,
      total: total ?? this.total,
      transactionCount: transactionCount ?? this.transactionCount,
    );
  }
}

// bool canAddToBudget(bool? income, TransactionSpecialType? transactionType) {
//   return income != true &&
//       transactionType != TransactionSpecialType.credit &&
//       transactionType != TransactionSpecialType.debt;
// }

// when adding a new table, make sure to enable syncing and that
// all relevant delete queries create delete logs
// Modify processSyncLogs to process the update/creation and delete!
// Modify syncData to process the newly created!
@DriftDatabase(tables: [
  Wallets,
  Transactions,
  Categories,
  CategoryBudgetLimits,
  // Labels,
  AssociatedTitles,
  Budgets,
  AppSettings,
  ScannerTemplates,
  DeleteLogs,
  Objectives,
])
class FinanceDatabase extends _$FinanceDatabase {
  // FinanceDatabase() : super(_openConnection());
  FinanceDatabase(QueryExecutor e) : super(e);

  // you should bump this number whenever you change or add a table definition
  @override
  int get schemaVersion => schemaVersionGlobal;

  @override
  MigrationStrategy get migration => _migrationStrategy;

  // Migration history
  // Use the line with global schema version
  // git log -p -L 22,22:lib\database\tables.dart

  // -int schemaVersionGlobal = 31;
  // +int schemaVersionGlobal = 33;
  // commit 2c8e50bbee8d8f75e2d537ab8ee28d1a2bb288c5
  // Tue Mar 21 02:22:21 2023 -0400

  // -int schemaVersionGlobal = 33;
  // +int schemaVersionGlobal = 34;
  // commit 812c0ada7ec346970d21e711d46f4fa11967b951
  // Tue Apr 25 01:18:51 2023 -0400

  // -int schemaVersionGlobal = 34;
  // +int schemaVersionGlobal = 35;
  // commit 339d6662acc413b03f0fdfbd828c6bca95897f17
  // Sun Jun 18 17:50:44 2023 -0400

  // -int schemaVersionGlobal = 35;
  // +int schemaVersionGlobal = 36;
  // commit 867daa0847f43c504b6a9b75f5613eb4d5b0fc71
  // Mon Jun 26 02:03:47 2023 -0400

  // -int schemaVersionGlobal = 36;
  // +int schemaVersionGlobal = 37;
  // Thu Aug 10 18:40:26 2023 -0400
  // commit c5099cd91c20d05d84bb271e87ca051f55080665

  // -int schemaVersionGlobal = 37;
  // +int schemaVersionGlobal = 38;
  // Sat Aug 12 03:26:31 2023 -0400
  // commit 3b1e604950ec04eba0a545991ba743954156246e

  Future<void> deleteEverything() {
    return transaction(() async {
      for (final table in allTables) {
        await delete(table).go();
      }
    });
  }

  // Future<bool> updateDateCreatedColumn() async {
  //   List<Transaction> transactionsList = await (select(transactions)).get();

  //   await batch((batch) {
  //     for (Transaction transaction in transactionsList) {
  //       batch.update(
  //         transactions,
  //         TransactionsCompanion(
  //           dateCreated: Value(
  //             DateTime(
  //               transaction.dateCreated.year,
  //               transaction.dateCreated.month,
  //               transaction.dateCreated.day,
  //               transaction.dateTimeCreated?.hour ?? 0,
  //               transaction.dateTimeCreated?.minute ?? 0,
  //             ),
  //           ),
  //         ),
  //         where: (t) => t.transactionPk.equals(transaction.transactionPk),
  //       );
  //     }
  //   });
  //   return true;
  // }

  // get all filtered transactions from earliest to oldest date created, paginated
  // Stream<List<Transaction>> watchAllTransactionsFiltered(
  //     {int? categoryPk, String? itemPk, int? limit, int? offset}) {
  //   return (categoryPk != null
  //           ? (select(transactions)
  //             ..where((tbl) => tbl.categoryFk.equals(categoryPk)))
  //           : itemPk != null
  //               ? (select(transactions)
  //                 ..where((tbl) => tbl.labelFks.contains(itemPk)))
  //               : select(transactions)
  //         ..orderBy([(t) => OrderingTerm.desc(t.dateCreated)])
  //         ..limit(limit ?? DEFAULT_LIMIT, offset: offset ?? DEFAULT_OFFSET))
  //       .watch();
  // }

  // Stream<List<TransactionWithCategory>> getTransactionCategoryWithMonth(
  //   DateTime date, {
  //   String search = "",
  //   // Search will be ignored... if these params are passed in
  //   List<String> categoryFks = const [],
  // }) {
  //   JoinedSelectStatement<HasResultSet, dynamic> query;
  //   if (categoryFks.length > 0) {
  //     query = (select(transactions)
  //           ..where((tbl) {
  //             final dateCreated = tbl.dateCreated;
  //             return isOnDay(dateCreated, date) &
  //                 tbl.categoryFk.isIn(categoryFks);
  //           }))
  //         .join([
  //       leftOuterJoin(categories,
  //           categories.categoryPk.equalsExp(transactions.categoryFk))
  //     ]);
  //   } else if (search == "") {
  //     query = (select(transactions)
  //           ..where((tbl) {
  //             final dateCreated = tbl.dateCreated;
  //             return isOnDay(dateCreated, date);
  //           }))
  //         .join([
  //       leftOuterJoin(categories,
  //           categories.categoryPk.equalsExp(transactions.categoryFk))
  //     ]);
  //   } else {
  //     query = ((select(transactions)
  //           ..where((tbl) {
  //             final dateCreated = tbl.dateCreated;
  //             return isOnDay(dateCreated, date);
  //           }))
  //         .join([
  //       innerJoin(categories,
  //           categories.categoryPk.equalsExp(transactions.categoryFk))
  //     ]))
  //       ..where(categories.name.lower().like("%" + search.toLowerCase() + "%") |
  //           transactions.name.like("%" + search + "%"));
  //   }

  //   return query.watch().map((rows) => rows.map((row) {
  //         return TransactionWithCategory(
  //             category: row.readTable(categories),
  //             transaction: row.readTable(transactions));
  //       }).toList());
  // }

  //get the days that a transaction occurs on, specify search term, categories, or time period to list these
  // Stream<List<DateTime?>> watchDatesOfTransaction(
  //     {DateTime? startDate,
  //     DateTime? endDate,
  //     String search = "",
  //     // Search will be ignored... if these params are passed in
  //     List<String> categoryFks = const []}) {
  //   if (categoryFks.length > 0) {
  //     final query = (select(transactions)
  //       ..where((tbl) {
  //         if (startDate != null && endDate != null) {
  //           return tbl.dateCreated.isBiggerOrEqualValue(startDate) &
  //               tbl.dateCreated.isSmallerOrEqualValue(endDate) &
  //               tbl.categoryFk.isIn(categoryFks);
  //         } else {
  //           return tbl.categoryFk.isIn(categoryFks);
  //         }
  //       })
  //       ..orderBy([(t) => OrderingTerm.asc(t.dateCreated)]));
  //     DateTime previousDate = DateTime.now();
  //     return query.map((tbl) {
  //       DateTime currentDate = tbl.dateCreated.justDay();
  //       if (previousDate != currentDate) {
  //         previousDate = currentDate;
  //         return currentDate;
  //       } else {
  //         previousDate = currentDate;
  //         return null;
  //       }
  //     }).watch();
  //   } else if (search == "") {
  //     final query = (select(transactions)
  //       ..where((tbl) {
  //         if (startDate != null && endDate != null) {
  //           return tbl.dateCreated.isBiggerOrEqualValue(startDate) &
  //               tbl.dateCreated.isSmallerOrEqualValue(endDate);
  //         } else {
  //           return tbl.walletFk.isNotNull();
  //         }
  //       })
  //       ..orderBy([(t) => OrderingTerm.asc(t.dateCreated)]));
  //     DateTime previousDate = DateTime.now();
  //     return query.map((tbl) {
  //       DateTime currentDate = tbl.dateCreated.justDay();
  //       if (previousDate != currentDate) {
  //         previousDate = currentDate;
  //         return currentDate;
  //       } else {
  //         previousDate = currentDate;
  //         return null;
  //       }
  //     }).watch();
  //   } else {
  //     final query = ((select(transactions)
  //           ..where((tbl) {
  //             if (startDate != null && endDate != null) {
  //               return tbl.dateCreated.isBiggerOrEqualValue(startDate) &
  //                   tbl.dateCreated.isSmallerOrEqualValue(endDate);
  //             } else {
  //               return tbl.walletFk.isNotNull();
  //             }
  //           })
  //           ..orderBy([(t) => OrderingTerm.asc(t.dateCreated)]))
  //         .join([
  //       innerJoin(categories,
  //           categories.categoryPk.equalsExp(transactions.categoryFk))
  //     ]))
  //       ..where(categories.name.lower().like("%" + search.toLowerCase() + "%") |
  //           transactions.name.like("%" + search + "%"));
  //     DateTime previousDate = DateTime.now();
  //     return query.watch().map((rows) => rows.map((row) {
  //           DateTime currentDate = row.readTable(transactions).dateCreated.justDay();
  //           if (previousDate != currentDate) {
  //             previousDate = currentDate;
  //             return currentDate;
  //           } else {
  //             previousDate = currentDate;
  //             return null;
  //           }
  //         }).toList());
  //   }
  // }

  // watch all labels in a category (if given)
  // Stream<List<TransactionLabel>> watchAllLabelsInCategory(int? categoryPk) {
  //   return (categoryPk != null
  //           ? (select(labels)
  //             ..where((label) => label.categoryFk.equals(categoryPk)))
  //           : select(labels))
  //       .watch();
  // }

  // // watch all labels grouped by all category
  // Stream<List<TypedResult>> watchAllLabelsGroupedByCategory() {
  //   return (select(categories).join([
  //     innerJoin(labels, labels.categoryFk.equalsExp(categories.categoryPk))
  //   ])
  //         ..groupBy([categories.categoryPk]))
  //       .watch();
  // }

  Stream<List<ScannerTemplate>> watchAllScannerTemplates(
      {int? limit, int? offset}) {
    return (select(scannerTemplates)
          ..orderBy([(s) => OrderingTerm.asc(s.dateCreated)])
          ..limit(limit ?? DEFAULT_LIMIT, offset: offset ?? DEFAULT_OFFSET))
        .watch();
  }

  Future<List<ScannerTemplate>> getAllScannerTemplates(
      {int? limit, int? offset}) {
    return (select(scannerTemplates)
          ..orderBy([(s) => OrderingTerm.asc(s.dateCreated)])
          ..limit(limit ?? DEFAULT_LIMIT, offset: offset ?? DEFAULT_OFFSET))
        .get();
  }

  //Overwrite settings entry, it will always have id 0
  Future<int> createOrUpdateSettings(AppSetting setting) {
    return into(appSettings).insertOnConflictUpdate(setting);
  }

  Future<AppSetting> getSettings() {
    return (select(appSettings)..where((s) => s.settingsPk.equals(0)))
        .getSingle();
  }

  //create or update a new wallet
  Future<int> createOrUpdateScannerTemplate(ScannerTemplate scannerTemplate,
      {bool insert = false}) {
    scannerTemplate =
        scannerTemplate.copyWith(dateTimeModified: Value(DateTime.now()));
    ScannerTemplatesCompanion companionToInsert =
        scannerTemplate.toCompanion(true);

    if (insert) {
      // Use auto incremented ID when inserting
      companionToInsert =
          companionToInsert.copyWith(scannerTemplatePk: Value.absent());
    }

    return into(scannerTemplates)
        .insert((companionToInsert), mode: InsertMode.insertOrReplace);
  }

  Expression<bool> evaluateIfNull(
      Expression<bool> expression, value, evaluationIfValueNull) {
    if (value == null) return Constant(evaluationIfValueNull);
    return expression;
  }

  // Stream<Map<String, ListSubCategoriesWithMainCategory>>
  //     watchAllSubCategoriesIndexedByMainCategoryPk() {
  //   final totalCount = transactions.transactionPk.count();

  //   return ((select(categories)..orderBy([(w) => OrderingTerm.asc(w.order)]))
  //           .join([
  //     leftOuterJoin(transactions,
  //         transactions.categoryFk.equalsExp(categories.categoryPk)),
  //   ])
  //         ..groupBy([categories.categoryPk])
  //         ..addColumns([totalCount]))
  //       .watch()
  //       .map((rows) {
  //     Map<String, ListSubCategoriesWithMainCategory> indexedByPk = {};
  //     for (TypedResult row in rows) {
  //       TransactionCategory category = row.readTable(categories);
  //       indexedByPk[category.categoryPk] = ListSubCategoriesWithMainCategory(
  //           mainCategory: CategoryWithDetails(
  //               category: category, numberTransactions: row.read(totalCount)),
  //           subcategories: rows
  //               .where((TypedResult row) =>
  //                   row.readTable(categories).mainCategoryPk ==
  //                   category.categoryPk)
  //               .map((row) => row.readTable(categories))
  //               .toList());
  //     }
  //     return indexedByPk;
  //   });
  // }

  Future<ScannerTemplate> getScannerTemplateInstance(String scannerTemplatePk) {
    return (select(scannerTemplates)
          ..where((s) => s.scannerTemplatePk.equals(scannerTemplatePk)))
        .getSingle();
  }

  Future deleteScannerTemplate(String scannerTemplatePk) async {
    await createDeleteLog(DeleteLogType.ScannerTemplate, scannerTemplatePk);
    return (delete(scannerTemplates)
          ..where((s) => s.scannerTemplatePk.equals(scannerTemplatePk)))
        .go();
  }

  Future<int> capitalizeFirst() async {
    List<Transaction> allTransactions = await (select(transactions)).get();
    List<Transaction> transactionsToUpdate = [];
    for (Transaction transaction in allTransactions) {
      String newName = transaction.name.capitalizeFirst;
      if (transaction.name != newName)
        transactionsToUpdate.add(transaction.copyWith(
            name: newName, dateTimeModified: Value(DateTime.now())));
    }
    await updateBatchTransactionsOnly(transactionsToUpdate);
    return transactionsToUpdate.length;
  }
}

class TotalWithCount {
  final double total;
  final int count;

  TotalWithCount({required this.total, required this.count});

  @override
  String toString() {
    return 'TotalWithCount(total: $total, count: $count)';
  }
}

class TransactionWithCount {
  final Transaction transaction;
  final int count;

  TransactionWithCount({required this.transaction, required this.count});

  @override
  String toString() {
    return 'TransactionWithCount(transaction: $transaction, count: $count)';
  }
}

class EarliestLatestDateTime {
  final DateTime earliest;
  final DateTime latest;

  EarliestLatestDateTime({required this.earliest, required this.latest});

  @override
  String toString() {
    return 'EarliestLatestDateTime(earliest: $earliest, latest: $latest)';
  }
}

enum TitleType {
  TitleExists,
  CategoryName,
  SubCategoryName,
  PartialTitleExists,
}

class TransactionAssociatedTitleWithCategory {
  final TransactionAssociatedTitle title;
  final TransactionCategory category;
  final TitleType type;
  final String? partialTitleString;

  TransactionAssociatedTitleWithCategory({
    required this.type,
    required this.title,
    required this.category,
    this.partialTitleString,
  });

  @override
  String toString() {
    return 'TransactionAssociatedTitleWithCategory(type: $type, title: $title, category: $category, partialTitleString: $partialTitleString)';
  }
}
