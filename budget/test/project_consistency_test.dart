// Fast checks that catch the mistakes that are easiest to make in this project.
// They only read files, so they run in a second and need no emulator or database.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('pubspec version is a plain semantic version', () {
    final match = RegExp(r'^version:\s*(\S+)\s*$', multiLine: true)
        .firstMatch(_read('pubspec.yaml'));
    expect(match, isNotNull, reason: 'pubspec.yaml has no version line');
    expect(RegExp(r'^\d+\.\d+\.\d+(\+\d+)?$').hasMatch(match!.group(1)!), isTrue,
        reason: 'use MAJOR.MINOR.PATCH, e.g. 2.1.0');
  });

  test('the newest changelog entry matches the pubspec version', () {
    final version = RegExp(r'^version:\s*(\d+\.\d+\.\d+)', multiLine: true)
        .firstMatch(_read('pubspec.yaml'))!
        .group(1)!;
    final changelog = _read('lib/widgets/showChangelog.dart');
    final newest = RegExp(r'^\s*< (\d+\.\d+\.\d+)\s*$', multiLine: true)
        .firstMatch(changelog)
        ?.group(1);
    expect(newest, version,
        reason:
            'bump the version in pubspec.yaml and add "< $version" at the top '
            'of getChangelogString() in showChangelog.dart');
  });

  test('transaction types are only ever appended (they are stored by index)',
      () {
    final tables = _read('lib/database/tables.dart');
    final body = RegExp(r'enum TransactionSpecialType \{([^}]*)\}')
        .firstMatch(tables)!
        .group(1)!;
    final names = body
        .split('\n')
        .map((line) => line.replaceAll(RegExp(r'//.*'), '').trim())
        .where((line) => line.isNotEmpty)
        .map((line) => line.replaceAll(',', '').trim())
        .toList();
    expect(
        names,
        [
          'upcoming',
          'subscription',
          'repetitive',
          'credit',
          'debt',
          'refund',
        ],
        reason:
            'Reordering or removing a type would corrupt existing data. Only add new ones at the end.');
  });

  test('every translation file is valid JSON', () {
    final files = Directory('assets/translations/generated')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'));
    expect(files, isNotEmpty);
    for (final file in files) {
      expect(() => json.decode(file.readAsStringSync()), returnsNormally,
          reason: '${file.path} is not valid JSON');
    }
  });

  test('English has every key the new features use', () {
    final english =
        json.decode(_read('assets/translations/generated/en.json')) as Map;
    for (final key in [
      'refund',
      'app-icon',
      'app-icon-description',
      'icon-white',
      'icon-black',
      'icon-style-rings',
      'icon-style-ledger',
      'set-up-monthly-transfer',
      'duplicates-skipped',
      'lock-again-after',
      'credit-card',
      'credit-card-description',
      'credit-limit',
      'credit-limit-description',
      'no-credit-limit',
      'already-owed',
      'you-owe-amount',
      'amount-in-credit',
      'amount-available',
      'amount-over-limit',
      'over-credit-limit',
      'pay-bill',
      'pay-bill-from',
      'card-bill-payment',
      'change-to-bill-payment',
      'change-to-bill-payment-question',
      'change-to-bill-payment-description',
      'which-card-was-paid',
      'change',
    ]) {
      expect(english.containsKey(key), isTrue,
          reason: 'missing "$key" in en.json');
    }
  });

  test('strings missing from a language fall back to English', () {
    expect(_read('lib/struct/languageMap.dart'),
        contains('fallbackLocale: supportedLocales["en"]'));
  });

  test('English has every key written directly in the code', () {
    final english =
        json.decode(_read('assets/translations/generated/en.json')) as Map;
    final usage = RegExp(r"""["']([^"'\n$]+)["']\s*\.tr\(""");
    final missing = <String>{};
    for (final file in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final code = file
          .readAsLinesSync()
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');
      for (final match in usage.allMatches(code)) {
        final key = match.group(1)!;
        if (!english.containsKey(key)) missing.add('$key (${file.path})');
      }
    }
    expect(missing, isEmpty, reason: 'add these keys to en.json');
  });

  test('only Chinese, Japanese and Korean files contain those scripts', () {
    final cjk = RegExp(r'[\u3040-\u30ff\u4e00-\u9fff\uac00-\ud7af]');
    for (final file in Directory('assets/translations/generated')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))) {
      final name = file.uri.pathSegments.last;
      if (['zh.json', 'zh-Hant.json', 'ja.json', 'ko.json'].contains(name)) {
        continue;
      }
      expect(cjk.hasMatch(file.readAsStringSync()), isFalse,
          reason: '$name contains Chinese, Japanese or Korean text');
    }
  });

  test('the {app} placeholder is not translated', () {
    for (final file in Directory('assets/translations/generated')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))) {
      final strings = json.decode(file.readAsStringSync()) as Map;
      for (final key in [
        'about-app',
        'app-is-open-source',
        'rate-app',
        'rate-app-subtitle',
        'onboarding-title-1',
        'onboarding-title-3',
      ]) {
        final text = (strings[key] ?? '').toString();
        expect(text.replaceAll('{app}', ''), isNot(matches(RegExp(r'[{}]'))),
            reason: '"$key" in ${file.path} must use {app}');
      }
    }
  });

  test('every launcher icon referenced in the manifest exists', () {
    final manifest = _read('android/app/src/main/AndroidManifest.xml');
    final names = RegExp(r'@mipmap/([a-z0-9_]+)')
        .allMatches(manifest)
        .map((m) => m.group(1)!)
        .toSet();
    expect(names, isNotEmpty);
    final available = Directory('android/app/src/main/res')
        .listSync()
        .whereType<Directory>()
        .where((d) => d.path.contains('mipmap'))
        .expand((d) => d.listSync().whereType<File>())
        .map((f) => f.uri.pathSegments.last.split('.').first)
        .toSet();
    for (final name in names) {
      expect(available.contains(name), isTrue,
          reason: 'missing icon resource @mipmap/$name');
    }
  });
}
