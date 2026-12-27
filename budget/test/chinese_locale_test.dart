import 'package:budget/struct/chineseLocale.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? scriptFor(String? script, String? country) =>
      getChineseLocale(Locale.fromSubtags(
              languageCode: 'zh', scriptCode: script, countryCode: country))
          ?.scriptCode;

  test('the script decides between Simplified and Traditional', () {
    expect(scriptFor('Hant', 'TW'), 'Hant');
    expect(scriptFor('Hans', 'CN'), 'Hans');
    expect(scriptFor('Hans', 'HK'), 'Hans');
  });

  test('without a script the region decides', () {
    expect(scriptFor(null, 'TW'), 'Hant');
    expect(scriptFor(null, 'HK'), 'Hant');
    expect(scriptFor(null, 'CN'), 'Hans');
    expect(scriptFor(null, null), 'Hans');
  });

  test('other languages are left alone', () {
    expect(getChineseLocale(const Locale('en', 'HK')), isNull);
  });
}
