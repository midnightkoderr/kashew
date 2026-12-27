import 'package:budget/struct/missingRates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Set<String> missing(String main, List<String?> accounts,
          [Set<String> rates = const {}]) =>
      getCurrenciesWithoutRate(
          mainCurrency: main,
          accountCurrencies: accounts,
          hasRate: rates.contains);

  test('accounts in one currency need no rate', () {
    expect(missing('inr', ['inr', 'inr', null]), isEmpty);
  });

  test('another currency needs a rate', () {
    expect(missing('inr', ['inr', 'usd']), {'usd'});
    expect(missing('inr', ['inr', 'usd', 'eur'], {'usd'}), {'eur'});
  });

  test('nothing is missing once the other currencies have a rate', () {
    expect(missing('inr', ['inr', 'usd'], {'usd'}), isEmpty);
    // The rates were entered while inr was the main currency
    expect(missing('usd', ['inr', 'usd'], {'usd'}), isEmpty);
  });
}
