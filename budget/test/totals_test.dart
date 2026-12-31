import 'dart:ffi';

import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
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
    database = FinanceDatabase(NativeDatabase.memory());
    appStateSettings = {
      'selectedWalletPk': 'bank',
      'cachedCurrencyExchange': {},
      // 1 usd is 80 inr
      'customCurrencyAmounts': {'inr': 80, 'usd': 1},
    };
    for (final (int order, String pk, String currency) in [
      (0, 'bank', 'inr'),
      (1, 'us', 'usd'),
    ]) {
      await database.into(database.wallets).insert(WalletsCompanion.insert(
          walletPk: Value(pk),
          name: pk,
          order: order,
          currency: Value(currency)));
    }
    await database.into(database.categories).insert(CategoriesCompanion.insert(
        categoryPk: const Value('food'), name: 'food', order: 0));
    await database.into(database.objectives).insert(ObjectivesCompanion.insert(
        objectivePk: const Value('goal'),
        name: 'goal',
        amount: 1000,
        order: 0));
    for (final (String wallet, double amount, String? goal, bool paid) in [
      ('bank', 100.0, 'goal', true),
      ('us', 2.0, 'goal', true),
      ('bank', 500.0, 'goal', false),
      ('bank', -40.0, null, true),
    ]) {
      await database.into(database.transactions).insert(
          TransactionsCompanion.insert(
              name: 'test',
              amount: amount,
              note: '',
              categoryFk: 'food',
              walletFk: Value(wallet),
              income: Value(amount > 0),
              paid: Value(paid),
              objectiveFk: Value(goal)));
    }
  });
  tearDown(() => database.close());

  test('the total of a goal counts what was paid toward it', () async {
    final allWallets = await database.watchAllWalletsIndexed().first;
    expect(
        await database.getTotalTowardsObjective(
            allWallets, 'goal', ObjectiveType.goal),
        closeTo(260, 0.001));
  });

  test('the total of a search covers all accounts', () async {
    final allWallets = await database.watchAllWalletsIndexed().first;
    final result =
        await database.watchTotalWithCountOfSearch(allWallets, null).first;
    expect(result.total, closeTo(220, 0.001));
    expect(result.count, 4);
  });
}
