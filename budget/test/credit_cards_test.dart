// A purchase with a credit card counts as spending once: when it is made, not
// again when the bill is paid.
import 'dart:ffi';

import 'package:budget/database/tables.dart';
import 'package:budget/pages/addWalletPage.dart';
import 'package:budget/pages/transactionFilters.dart';
import 'package:budget/struct/cardBillPayment.dart';
import 'package:budget/struct/creditCards.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/open.dart';

CardEntry entry(String pk, double amount, [String card = 'card']) => CardEntry(
    transactionPk: pk, walletPk: card, amount: amount, decimals: 2);

void main() {
  group('what a card owes', () {
    test('follows from the balance', () {
      expect(CreditCards.owed(-1000, 2), 1000);
      expect(CreditCards.owed(200, 2), 0);
      expect(CreditCards.inCredit(200, 2), 200);
      expect(CreditCards.inCredit(-1000, 2), 0);
    });
    test('is taken off the limit', () {
      expect(CreditCards.available(-1000, 50000, 2), 49000);
      expect(CreditCards.available(200, 50000, 2), 50200);
      expect(CreditCards.available(-60000, 50000, 2), 0);
      expect(CreditCards.overLimit(-60000, 50000, 2), 10000);
      expect(CreditCards.overLimit(-50000, 50000, 2), 0);
    });
    test('has no limit when none was entered', () {
      expect(CreditCards.available(-1000, null, 2), isNull);
      expect(CreditCards.overLimit(-1000, null, 2), 0);
    });
    test('ignores rounding errors', () {
      expect(CreditCards.owed(-(0.1 + 0.2) + 0.3, 2), 0);
      expect(CreditCards.owed(-(0.1 + 0.2), 2), 0.3);
      expect(CreditCards.owed(-0.00000001, 8), 0.00000001);
    });
  });

  group('borrowed purchases, newest first', () {
    test('all of them before a payment', () {
      expect(CreditCards.borrowed([entry('b', -300), entry('a', -700)]),
          {'a', 'b'});
    });
    test('none after paying everything, or too much', () {
      expect(
          CreditCards.borrowed(
              [entry('pay', 1000), entry('b', -300), entry('a', -700)]),
          isEmpty);
      expect(CreditCards.borrowed([entry('pay', 1500), entry('a', -700)]),
          isEmpty);
    });
    test('a part payment clears the oldest first', () {
      expect(
          CreditCards.borrowed(
              [entry('pay', 700), entry('b', -300), entry('a', -700)]),
          {'b'});
    });
    test('partly paid is still borrowed', () {
      expect(
          CreditCards.borrowed(
              [entry('pay', 699), entry('b', -300), entry('a', -700)]),
          {'a', 'b'});
    });
    test('cards do not pay for each other', () {
      expect(
          CreditCards.borrowed([
            entry('pay', 700, 'other'),
            entry('b', -700, 'other'),
            entry('a', -700),
          ]),
          {'a'});
    });
    test('amounts that do not add up exactly', () {
      expect(
          CreditCards.borrowed(
              [entry('pay', 0.3), entry('b', -0.2), entry('a', -0.1)]),
          isEmpty);
    });
  });

  group('in the database', () {
    late AllWallets allWallets;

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
      SharedPreferences.setMockInitialValues({});
      sharedPreferences = await SharedPreferences.getInstance();
      database = FinanceDatabase(NativeDatabase.memory());
      appStateSettings = {
        'selectedWalletPk': '0',
        'cachedCurrencyExchange': {},
        // 1 usd is 80 inr
        'customCurrencyAmounts': {'inr': 80, 'usd': 1},
      };
      for (final (int order, String pk, String currency, bool isCredit) in [
        (0, '0', 'inr', false),
        (1, 'card', 'inr', true),
        (2, 'us-card', 'usd', true),
      ]) {
        await database.into(database.wallets).insert(WalletsCompanion.insert(
            walletPk: Value(pk),
            name: pk,
            order: order,
            currency: Value(currency),
            isCredit: Value(isCredit),
            creditLimit: Value(isCredit ? 50000 : null)));
      }
      for (final (int order, String pk) in [(0, '0'), (1, 'food')]) {
        await database.into(database.categories).insert(
            CategoriesCompanion.insert(
                categoryPk: Value(pk), name: pk, order: order));
      }
      allWallets = await database.watchAllWalletsIndexed().first;
    });
    tearDown(() => database.close());

    Future<void> spend(String pk, String walletPk, double amount, int day) =>
        database.into(database.transactions).insert(
            TransactionsCompanion.insert(
                transactionPk: Value(pk),
                name: pk,
                amount: -amount,
                note: '',
                categoryFk: 'food',
                walletFk: Value(walletPk),
                dateCreated: Value(DateTime(2026, 12, day)),
                paid: const Value(true)));

    Future<double> balance(String walletPk) async =>
        await database.watchTotalOfWalletNoConversion(walletPk).first ?? 0;
    // The number on the home page
    Future<double> total({required bool income}) async =>
        (await database
                .watchTotalWithCountOfWallet(
                    isIncome: income,
                    allWallets: allWallets,
                    onlyIncomeAndExpense: true)
                .first)!
            .total;
    Future<Set<String>> borrowed() async =>
        (await database.watchBorrowedTransactions().first).transactionPks;

    // The same two halves as TransferBalancePopup makes
    Future<void> payBill(double amount) async {
      final date = DateTime(2026, 12, 30);
      final pk = await createCorrectionTransaction(
          amount, allWallets.indexedByPk['card']!,
          dateTime: date);
      await createCorrectionTransaction(-amount, allWallets.indexedByPk['0']!,
          dateTime: date, pairedTransactionFk: pk);
    }

    test('a purchase and its bill count once', () async {
      await spend('groceries', 'card', 1000, 1);
      expect(await total(income: false), -1000);
      expect(await balance('card'), -1000);
      expect(await balance('0'), 0);
      expect(await borrowed(), {'groceries'});

      await payBill(1000);
      expect(await total(income: false), -1000);
      expect(await total(income: true), 0);
      expect(await balance('card'), 0);
      expect(await balance('0'), -1000);
      expect(await borrowed(), isEmpty);
    });

    test('a part payment clears the oldest purchase', () async {
      await spend('new', 'card', 300, 2);
      await spend('old', 'card', 700, 1);
      await payBill(700);
      expect(await borrowed(), {'new'});
    });

    // What the Borrowed box on the home page and the Loans page show
    Future<TotalWithCount> loans({required bool? isCredit}) async =>
        (await database
            .watchTotalWithCountOfCreditDebt(
                allWallets: allWallets, isCredit: isCredit, selectedTab: null)
            .first)!;
    Future<Set<String>> loansList({required bool? isCredit}) async =>
        (await database.watchAllCreditDebtTransactions(isCredit, null).first)
            .map((transaction) => transaction.transactionPk)
            .toSet();

    test('card purchases are part of the borrowed money', () async {
      await spend('lunch', '0', 100, 1);
      await spend('old', 'card', 700, 1);
      await spend('new', 'card', 300, 2);
      for (final bool? isCredit in [null, false]) {
        expect((await loans(isCredit: isCredit)).total, 1000);
        expect((await loans(isCredit: isCredit)).count, 2);
        expect(await loansList(isCredit: isCredit), {'old', 'new'});
      }
      expect((await loans(isCredit: true)).count, 0);
      expect(await loansList(isCredit: true), isEmpty);

      // Only the rest of a purchase that is partly paid is still borrowed
      await payBill(200);
      expect((await loans(isCredit: false)).total, 800);
      expect(await loansList(isCredit: false), await borrowed());
      await payBill(600);
      expect((await loans(isCredit: false)).total, 200);
      expect(await loansList(isCredit: false), {'new'});
      expect(await borrowed(), {'new'});

      await payBill(200);
      expect((await loans(isCredit: false)).total, 0);
      expect(await loansList(isCredit: false), isEmpty);
    });

    test('a purchase is borrowed after money on the account is corrected',
        () async {
      final card = allWallets.indexedByPk['card']!;
      // A normal account with money that was changed to a credit card
      await createCorrectionTransaction(5000, card,
          dateTime: DateTime(2026, 11, 1));
      await spend('groceries', 'card', 100, 1);
      expect(await borrowed(), isEmpty);
      expect((await loans(isCredit: false)).total, 0);

      // The total balance is updated to what is owed: from 4900 to -100
      await createCorrectionTransaction(-5000, card,
          dateTime: DateTime(2026, 12, 2));
      expect(await balance('card'), -100);
      expect(await borrowed(), {'groceries'});
      expect(await loansList(isCredit: false), {'groceries'});
      expect((await loans(isCredit: false)).total, 100);
    });

    test('borrowed money of a card and a loan are added up', () async {
      await spend('groceries', 'card', 1000, 1);
      await database.into(database.transactions).insert(
          TransactionsCompanion.insert(
              transactionPk: const Value('loan'),
              name: 'loan',
              amount: 50,
              note: '',
              categoryFk: 'food',
              walletFk: const Value('0'),
              income: const Value(true),
              type: const Value(TransactionSpecialType.debt),
              dateCreated: Value(DateTime(2026, 12, 1)),
              paid: const Value(true)));
      expect((await loans(isCredit: false)).total, 1050);
      expect(await loansList(isCredit: false), {'groceries', 'loan'});
    });

    test('the filter Borrowed finds card purchases', () async {
      await spend('lunch', '0', 100, 1);
      await spend('groceries', 'card', 1000, 1);
      final total = await database
          .watchTotalCountOfTransactionsWithSearchFilters(
              allWallets: allWallets,
              searchFilters: SearchFilters(
                  transactionTypes: [TransactionSpecialType.debt]))
          .first;
      expect(total!.count, 1);
      expect(total.total, -1000);
    });

    test('purchases from other accounts are never borrowed', () async {
      await spend('lunch', '0', 100, 1);
      expect(await borrowed(), isEmpty);
    });

    test('a bill saved as an expense can be corrected', () async {
      await spend('groceries', 'card', 1000, 1);
      await spend('bill', '0', 1000, 20);
      expect(await total(income: false), -2000);

      final expense = await database.getTransactionFromPk('bill');
      await changeToBillPayment(
          allWallets, expense, allWallets.indexedByPk['card']!);

      expect(await total(income: false), -1000);
      expect(await total(income: true), 0);
      expect(await balance('card'), 0);
      expect(await balance('0'), -1000);
      expect(await borrowed(), isEmpty);

      // The two halves know each other, so they are changed or deleted together
      final bill = await database.getTransactionFromPk('bill');
      final other =
          await database.getCloselyRelatedBalanceCorrectionTransaction(bill);
      expect(other?.walletFk, 'card');
      expect(other?.amount, 1000);
      expect(
          (await database.getCloselyRelatedBalanceCorrectionTransaction(other!))
              ?.transactionPk,
          'bill');
    });

    test('a corrected bill is converted to the currency of the card', () async {
      await spend('bill', '0', 800, 20);
      await changeToBillPayment(
          allWallets,
          await database.getTransactionFromPk('bill'),
          allWallets.indexedByPk['us-card']!);
      expect(await balance('us-card'), closeTo(10, 1e-9));
      expect(await balance('0'), -800);
    });

    test('a limit can be removed, and so can the credit card tag', () async {
      final card = await database.getWalletInstance('card');
      await database
          .createOrUpdateWallet(card.copyWith(creditLimit: Value(null)));
      expect((await database.getWalletInstance('card')).creditLimit, isNull);
      expect((await database.getWalletInstance('card')).isCredit, isTrue);

      await spend('groceries', 'card', 1000, 1);
      await database.createOrUpdateWallet(card.copyWith(isCredit: false));
      expect(await borrowed(), isEmpty);
    });
  });
}
