import 'package:flutter/widgets.dart';

// Which Chinese translation to use for a device language.
// Returns null when the device language is not Chinese
Locale? getChineseLocale(Locale deviceLocale) {
  if (deviceLocale.languageCode != "zh") return null;
  bool isTraditional = deviceLocale.scriptCode == null
      ? ["TW", "HK", "MO"].contains(deviceLocale.countryCode)
      : deviceLocale.scriptCode == "Hant";
  return Locale.fromSubtags(
      languageCode: "zh", scriptCode: isTraditional ? "Hant" : "Hans");
}
