import 'package:budget/struct/amountPrivacy.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => AmountPrivacy.revealed = false);

  test('only hides when switched on and not revealed', () {
    expect(AmountPrivacy.isHiding('off'), isFalse);
    expect(AmountPrivacy.isHiding(null), isFalse);
    expect(AmountPrivacy.isHiding('blur'), isTrue);
    expect(AmountPrivacy.isHiding('mask'), isTrue);
    AmountPrivacy.revealed = true;
    expect(AmountPrivacy.isHiding('mask'), isFalse);
    expect(AmountPrivacy.isOn('mask'), isTrue);
  });

  test('stars keep the currency symbol in its place', () {
    expect(AmountPrivacy.hide('mask', symbol: '₹'), '₹****');
    expect(
        AmountPrivacy.hide('mask', symbol: '€', symbolFirst: false), '**** €');
    expect(AmountPrivacy.hide('mask', symbol: '', currencyName: ' INR'),
        '**** INR');
  });

  test('only the amounts in a text are blurred', () {
    String amount = AmountPrivacy.hide('blur', symbol: '₹');
    final parts = AmountPrivacy.split('$amount left of $amount');
    expect(parts.map((part) => part.text).toList(),
        ['₹', '****', ' left of ₹', '****']);
    expect(parts.map((part) => part.isBlurred).toList(),
        [false, true, false, true]);
    expect(AmountPrivacy.hasBlurredPart('₹****'), isFalse);
  });

  testWidgets('TextFont draws the hidden part as a shadow only',
      (tester) async {
    appStateSettings = {'font': 'Avenir', 'locale': 'en'};
    for (final (bool auto, bool rich) in [
      (false, false),
      (true, false),
      (false, true),
    ]) {
      await tester.pumpWidget(MaterialApp(
        home: TextFont(
          text: AmountPrivacy.hide('blur', symbol: '₹'),
          textColor: Colors.black,
          autoSizeText: auto,
          maxLines: 1,
          richTextSpan: rich ? [const TextSpan(text: ' total')] : null,
        ),
      ));
      final spans = <TextSpan>[];
      tester
          .widget<RichText>(find.byType(RichText).last)
          .text
          .visitChildren((span) {
        if (span is TextSpan && span.text != null) spans.add(span);
        return true;
      });
      final hidden =
          spans.singleWhere((s) => s.text == AmountPrivacy.blurredDigits);
      expect(hidden.style?.color, Colors.transparent);
      expect(hidden.style?.shadows, isNotEmpty);
      expect(spans.first.text, '₹');
    }
  });
}
