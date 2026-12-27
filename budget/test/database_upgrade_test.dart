// Upgrades the databases of released versions to the current one, the same way
// as importing an old backup, and checks that no value was lost or changed.
import 'dart:ffi';
import 'dart:io';

import 'package:budget/database/restoreDatabase.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart' hide Row;

typedef Tables = Map<String, List<Map<String, Object?>>>;

// Values an upgrade changes on purpose, as "table.column". Say why
const Set<String> changedOnPurpose = {};

void main() {
  late Directory folder;

  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () {
      try {
        return DynamicLibrary.open('libsqlite3.so');
      } catch (e) {
        return DynamicLibrary.open('libsqlite3.so.0');
      }
    });
  });
  setUp(() {
    folder = Directory.systemTemp.createTempSync('kashew-upgrade');
    appStateSettings = {'selectedWalletPk': '0'};
  });
  tearDown(() => folder.deleteSync(recursive: true));

  List<String> tableNames(Database db) => [
        for (final row in db.select("SELECT name FROM sqlite_master WHERE "
            "type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name"))
          row['name'] as String
      ];

  Tables readAll(String path) {
    final db = sqlite3.open(path);
    final result = {
      for (final table in tableNames(db))
        table: [
          for (final row in db.select('SELECT * FROM "$table" ORDER BY rowid'))
            Map<String, Object?>.of(row)
        ]
    };
    db.dispose();
    return result;
  }

  // Not the default values: some hold the time the database was made
  Map<String, Set<String>> readStructure(String path) {
    final db = sqlite3.open(path);
    final result = {
      for (final table in tableNames(db))
        table: {
          for (final column in db.select('PRAGMA table_info("$table")'))
            '${column['name']} ${column['type']} '
                'required:${column['notnull']} key:${column['pk']}'
        }
    };
    db.dispose();
    return result;
  }

  // Opens a database with the app, which makes or upgrades it, and reads every
  // table with the app's own classes
  Future<void> openWithApp(String path) async {
    database = FinanceDatabase(NativeDatabase(File(path)));
    for (final table in database.allTables) {
      final rows = await database.select(table).get();
      final count = await database
          .customSelect('SELECT COUNT(*) AS c FROM "${table.actualTableName}"')
          .getSingle();
      expect(rows.length, count.read<int>('c'));
    }
    await database.close();
  }

  final fixtures = Directory('test/fixtures')
      .listSync()
      .whereType<File>()
      .where((file) => p.basename(file.path).startsWith('database_v'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  test('there is a sample of the current database version', () {
    expect(fixtures.map((file) => p.basename(file.path)),
        contains('database_v$schemaVersionGlobal.sql'),
        reason: 'The database version was raised. Add a sample of the new '
            'version, and keep the old ones');
  });

  for (final fixture in fixtures) {
    final name = p.basenameWithoutExtension(fixture.path);

    test('$name keeps all its data', () async {
      final backup = p.join(folder.path, 'backup.sql');
      final db = sqlite3.open(backup);
      db.execute(fixture.readAsStringSync());
      db.dispose();
      final before = readAll(backup);
      // A sample without data would pass whatever happens
      expect(before.values.where((rows) => rows.isEmpty), isEmpty);

      final restore =
          DatabaseRestore(folder.path, schemaVersion: schemaVersionGlobal);
      restore.stageFile(backup);
      restore.applyPending();
      await openWithApp(restore.current.path);

      final after = readAll(restore.current.path);
      for (final table in before.keys) {
        expect(after.keys, contains(table));
        expect(after[table]!.length, before[table]!.length,
            reason: 'The number of rows in $table');
        for (int i = 0; i < before[table]!.length; i++) {
          before[table]![i].forEach((column, value) {
            if (changedOnPurpose.contains('$table.$column')) return;
            expect(after[table]![i].containsKey(column), isTrue,
                reason: '$table.$column is gone');
            expect(after[table]![i][column], value,
                reason: '$table.$column in row $i was changed');
          });
        }
      }

      // The upgrade steps catch their errors and go on, so one that failed only
      // shows as a difference from a new install
      final fresh = p.join(folder.path, 'fresh.sqlite');
      await openWithApp(fresh);
      expect(readStructure(restore.current.path), readStructure(fresh));

      final upgraded = sqlite3.open(restore.current.path);
      expect(upgraded.userVersion, schemaVersionGlobal);
      expect(
          upgraded.select('PRAGMA integrity_check').single.values.single, 'ok');
      expect(upgraded.select('PRAGMA foreign_key_check'), isEmpty);
      upgraded.dispose();
    });
  }
}
