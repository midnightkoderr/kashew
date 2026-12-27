// Hides amounts of money on screen. The setting "hideAmounts" is one of
// AmountPrivacy.styles. The real amount is never part of what is shown: it is
// replaced by a text that is always the same, so its length gives nothing away.
class AmountPrivacy {
  static const String off = "off";
  static const String blurred = "blur";
  static const String masked = "mask";
  static const List<String> styles = [off, blurred, masked];

  static const String stars = "****";

  // An invisible character around the part TextFont draws blurred. Widgets that
  // don't know about it simply show the stars
  static const String _marker = "\u2063";
  static const String blurredDigits = "88,888";

  // True after the eye button was tapped, until the app is left
  static bool revealed = false;

  static bool isOn(dynamic style) => style == blurred || style == masked;

  static bool isHiding(dynamic style) => isOn(style) && revealed == false;

  static String hide(
    String style, {
    required String symbol,
    bool symbolFirst = true,
    String? currencyName,
  }) {
    String hidden = style == blurred ? _marker + stars + _marker : stars;
    return (symbolFirst ? symbol + hidden : hidden + " " + symbol).trim() +
        (currencyName ?? "");
  }

  static bool hasBlurredPart(String text) => text.contains(_marker);

  // Splits a text into its normal and its blurred parts, in order
  static List<({String text, bool isBlurred})> split(String text) {
    List<String> parts = text.split(_marker);
    return [
      for (int i = 0; i < parts.length; i++)
        if (parts[i] != "") (text: parts[i], isBlurred: i.isOdd),
    ];
  }
}
