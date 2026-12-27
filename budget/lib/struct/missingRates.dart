// Finds the currencies that are counted 1 to 1 because no rate was entered.
//
// Rates are stored relative to each other, and a currency without one counts
// as 1. So one currency without a rate is fine: the other rates are based on
// it. Normally that is the main currency.
Set<String> getCurrenciesWithoutRate({
  required String? mainCurrency,
  required Iterable<String?> accountCurrencies,
  required bool Function(String currency) hasRate,
}) {
  Set<String> withoutRate = {
    for (String? currency in [mainCurrency, ...accountCurrencies])
      if (currency != null && currency != "" && hasRate(currency) == false)
        currency
  };
  if (withoutRate.length <= 1) return {};
  return withoutRate..remove(mainCurrency);
}
