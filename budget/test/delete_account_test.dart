import 'dart:ffi';

import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () {
      try {
        return DynamicLibrary.open('libsqlite3.so');
      } catch (e) {
        return DynamicLibrary.open('libsqlite3.so.0');
      }
    });
  });

  setUp(() async {
    // Deleted transactions are also kept in the settings, to restore them
    SharedPreferences.setMockInitialValues({});
    sharedPreferences = await SharedPreferences.getInstance();
    database = FinanceDatabase(NativeDatabase.memory());
    appStateSettings = {
      // Not one of the accounts below, so no settings have to be saved
      'selectedWalletPk': 'none',
      'cachedCurrencyExchange': {},
      // 1 usd is 80 inr
      'customCurrencyAmounts': {'inr': 80, 'usd': 1},
    };
    for (final (int order, String pk, String currency) in [
      (0, '0', 'inr'),
      (1, 'us', 'usd'),
      (2, 'bank', 'inr'),
    ]) {
      await database.into(database.wallets).insert(WalletsCompanion.insert(
          walletPk: Value(pk),
          name: pk,
          order: order,
          currency: Value(currency)));
    }
  });
  tearDown(() => database.close());

  Future<void> addReferences(String walletPk) async {
    final date = DateTime(2027);
    await database.into(database.objectives).insert(
        ObjectivesCompanion.insert(
            objectivePk: const Value('goal'),
            name: 'goal',
            amount: 100,
            order: 0,
            walletFk: Value(walletPk)));
    await database.into(database.budgets).insert(BudgetsCompanion.insert(
        budgetPk: const Value('budget'),
        name: 'budget',
        amount: 50,
        startDate: date,
        endDate: date,
        periodLength: 1,
        order: 0,
        walletFk: Value(walletPk),
        walletFks: Value([walletPk, 'bank'])));
    await database.into(database.categoryBudgetLimits).insert(
        CategoryBudgetLimitsCompanion.insert(
            categoryLimitPk: const Value('limit'),
            categoryFk: '1',
            budgetFk: 'budget',
            amount: 10,
            walletFk: Value(walletPk)));
    await database.into(database.scannerTemplates).insert(
        ScannerTemplatesCompanion.insert(
            templateName: 'template',
            contains: 'paid',
            titleTransactionBefore: '',
            titleTransactionAfter: '',
            amountTransactionBefore: 'auto',
            amountTransactionAfter: 'auto',
            defaultCategoryFk: '-1',
            walletFk: Value(walletPk)));
  }

  Future<Objective> goal() => database.select(database.objectives).getSingle();
  Future<Budget> budget() => database.select(database.budgets).getSingle();
  Future<CategoryBudgetLimit> limit() =>
      database.select(database.categoryBudgetLimits).getSingle();
  Future<ScannerTemplate> template() =>
      database.select(database.scannerTemplates).getSingle();
  Future<List<String>> wallets() async =>
      (await database.select(database.wallets).get())
          .map((wallet) => wallet.name)
          .toList();

  test('what used a deleted account keeps its value', () async {
    await addReferences('us');
    await database.deleteWallet('us', 1);

    expect((await goal()).walletFk, '0');
    expect((await goal()).amount, 8000);
    expect((await budget()).walletFk, '0');
    expect((await budget()).amount, 4000);
    expect((await budget()).walletFks, ['bank']);
    expect((await limit()).walletFk, '0');
    expect((await limit()).amount, 800);
    expect((await template()).walletFk, '-1');
    expect(await wallets(), isNot(contains('us')));
  });

  test('merging moves everything to the other account', () async {
    await addReferences('us');
    await database.deleteWallet('us', 1, mergedIntoPk: 'bank');

    expect((await goal()).walletFk, 'bank');
    expect((await goal()).amount, 8000);
    expect((await budget()).walletFks, ['bank']);
    expect((await template()).walletFk, 'bank');
  });

  test('deleting the first account makes the next one the first', () async {
    await addReferences('0');
    await database.deleteWallet('0', 0);

    final first = await database.getWalletInstanceOrNull('0');
    expect(first?.name, 'us');
    expect(await wallets(), unorderedEquals(['us', 'bank']));
    expect((await goal()).walletFk, '0');
    expect((await goal()).amount, 1.25);
    expect((await budget()).walletFks, ['bank']);
    expect((await template()).walletFk, '-1');
  });

  test('what used the account that becomes the first one is unchanged',
      () async {
    await addReferences('us');
    await database.deleteWallet('0', 0);

    expect((await goal()).walletFk, '0');
    expect((await goal()).amount, 100);
    expect((await budget()).walletFks, ['0', 'bank']);
    expect((await template()).walletFk, '0');
  });
}
