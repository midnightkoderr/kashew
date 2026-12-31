// Opens the credit card screens, to catch errors that only show when drawing
import 'dart:async';
import 'dart:ffi' hide Size;

import 'package:budget/database/tables.dart';
import 'package:budget/pages/addWalletPage.dart';
import 'package:budget/struct/creditCards.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/creditCard.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/walletEntry.dart';
import 'package:drift/drift.dart' hide isNull, Column;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/open.dart';

void main() {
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

  Future<void> prepare(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      sharedPreferences = await SharedPreferences.getInstance();
      database = FinanceDatabase(NativeDatabase.memory());
      appStateSettings = {
        ...await getDefaultPreferences(),
        'selectedWalletPk': '0',
        'cachedCurrencyExchange': {},
        'customCurrencyAmounts': {},
      };
      for (final (int order, String pk, bool isCredit) in [
        (0, '0', false),
        (1, 'card', true),
      ]) {
        await database.into(database.wallets).insert(WalletsCompanion.insert(
            walletPk: Value(pk),
            name: pk,
            order: order,
            currency: const Value('inr'),
            isCredit: Value(isCredit),
            creditLimit: Value(isCredit ? 50000 : null)));
      }
      allWallets = await database.watchAllWalletsIndexed().first;
    });
  }

  Future<void> show(WidgetTester tester, Widget child,
      {double width = 360}) async {
    tester.view.physicalSize = Size(width * 3, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<AllWallets>.value(value: allWallets),
        Provider<BorrowedTransactions>.value(
            value: const BorrowedTransactions({})),
        ChangeNotifierProvider<SelectedWalletPk>.value(
            value: SelectedWalletPk(selectedWalletPk: '0')),
      ],
      child: MaterialApp(home: Scaffold(body: child)),
    ));
    await tester.pump(const Duration(seconds: 2));
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    // The screens used the database under the clock of the test, so waiting for
    // it here would never end
    unawaited(database.close());
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('the card and its amounts', (tester) async {
    await prepare(tester);
    await show(
        tester,
        Column(children: [
          CreditCardSummary(
              card: allWallets.indexedByPk['card']!,
              openPage: const SizedBox()),
          for (final pk in ['0', 'card'])
            AmountAccount(
              walletWithDetails: WalletWithDetails(
                  wallet: allWallets.indexedByPk[pk]!, totalSpent: -1000),
              textAlign: TextAlign.start,
              fontSize: 17,
            ),
        ]));
    expect(find.text('pay-bill'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('paying the bill', (tester) async {
    await prepare(tester);
    await show(
        tester,
        SingleChildScrollView(
          child: TransferBalancePopup(
            wallet: null,
            allowEditWallet: false,
            payCard: allWallets.indexedByPk['card'],
            initialAmount: 1000,
          ),
        ),
        // The letters of the test font are much wider than real ones
        width: 700);
    // The card is filled in, the account to pay from is not
    expect(find.textContaining('card'), findsWidgets);
    expect(find.textContaining('select-account'), findsWidgets);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('editing a card and an account', (tester) async {
    for (final (pk, isCredit) in [('card', true), ('0', false)]) {
      await prepare(tester);
      await show(
          tester,
          AddWalletPage(
            wallet: allWallets.indexedByPk[pk],
            routesToPopAfterDelete: RoutesToPopAfterDelete.None,
          ));
      expect(find.text('credit-card'), findsOneWidget);
      expect(find.text('credit-limit').hitTestable(),
          isCredit ? findsOneWidget : findsNothing);
      expect(tester.takeException(), isNull);
      await close(tester);
    }
  });
}
