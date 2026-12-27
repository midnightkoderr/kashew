import 'dart:ffi';
import 'dart:io';

import 'package:budget/database/backupProblem.dart';
import 'package:budget/database/restoreDatabase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Directory folder;
  late DatabaseRestore restore;

  setUpAll(() {
    // The file name without a version only exists with the development package
    open.overrideFor(OperatingSystem.linux, () {
      try {
        return DynamicLibrary.open('libsqlite3.so');
      } catch (e) {
        return DynamicLibrary.open('libsqlite3.so.0');
      }
    });
  });

  setUp(() {
    folder = Directory.systemTemp.createTempSync('kashew-restore');
    restore = DatabaseRestore(folder.path, schemaVersion: 46);
  });
  tearDown(() => folder.deleteSync(recursive: true));

  String path(String name) => p.join(folder.path, name);

  void createDatabase(String path, String title, {int version = 46}) {
    final db = sqlite3.open(path);
    db.execute('CREATE TABLE wallets (name TEXT)');
    db.execute('CREATE TABLE categories (name TEXT)');
    db.execute('CREATE TABLE transactions (name TEXT)');
    db.execute('INSERT INTO transactions VALUES (?)', [title]);
    db.userVersion = version;
    db.dispose();
  }

  String readTitle(File file) {
    final db = sqlite3.open(file.path);
    final title = db.select('SELECT name FROM transactions').first['name'];
    db.dispose();
    return title as String;
  }

  Matcher rejectedAs(BackupProblem problem) => throwsA(
      isA<BackupRejected>().having((e) => e.problem, 'problem', problem));

  test('a restore waits for the next start and keeps the old data', () {
    createDatabase(restore.current.path, 'old');
    createDatabase(path('backup.sql'), 'new');

    restore.stageFile(path('backup.sql'));
    expect(readTitle(restore.current), 'old');

    restore.applyPending();
    expect(readTitle(restore.current), 'new');
    expect(readTitle(restore.previous), 'old');
    expect(restore.pending.existsSync(), isFalse);
    expect(File(path('backup.sql')).existsSync(), isTrue);
  });

  test('a restore can be undone, and the undo can be undone', () {
    createDatabase(restore.current.path, 'old');
    createDatabase(path('backup.sql'), 'new');
    restore.stageFile(path('backup.sql'));
    restore.applyPending();

    restore.stagePrevious();
    restore.applyPending();
    expect(readTitle(restore.current), 'old');
    expect(readTitle(restore.previous), 'new');
  });

  test('the kept copy still has its database version', () {
    createDatabase(restore.current.path, 'old', version: 45);
    createDatabase(path('backup.sql'), 'new');
    restore.stageFile(path('backup.sql'));
    restore.applyPending();
    final db = sqlite3.open(restore.previous.path);
    expect(db.userVersion, 45);
    db.dispose();
  });

  test('a file that is not a backup changes nothing', () {
    createDatabase(restore.current.path, 'old');
    File(path('photo.jpg')).writeAsBytesSync(List.filled(5000, 7));
    File(path('empty.sql')).writeAsBytesSync([]);
    final other = sqlite3.open(path('other.sqlite'));
    other.execute('CREATE TABLE songs (name TEXT)');
    other.dispose();

    for (final name in ['photo.jpg', 'empty.sql', 'other.sqlite']) {
      expect(() => restore.stageFile(path(name)),
          rejectedAs(BackupProblem.notKashewBackup),
          reason: name);
    }
    expect(restore.pending.existsSync(), isFalse);
    expect(readTitle(restore.current), 'old');
  });

  test('a backup that was cut off is refused', () {
    createDatabase(path('backup.sql'), 'new');
    final bytes = File(path('backup.sql')).readAsBytesSync();
    File(path('cut.sql'))
        .writeAsBytesSync(bytes.sublist(0, bytes.length - 4096));
    expect(() => restore.stageFile(path('cut.sql')),
        rejectedAs(BackupProblem.damaged));
    expect(restore.pending.existsSync(), isFalse);
  });

  test('older backups are accepted, newer ones are refused', () {
    createDatabase(path('older.sql'), 'older', version: 40);
    createDatabase(path('newer.sql'), 'newer', version: 47);
    restore.stageFile(path('older.sql'));
    expect(restore.pending.existsSync(), isTrue);
    expect(() => restore.stageFile(path('newer.sql')),
        rejectedAs(BackupProblem.newerVersion));
  });

  test('a damaged current database is still kept and can be replaced', () {
    restore.current.writeAsBytesSync(List.filled(5000, 7));
    createDatabase(path('backup.sql'), 'new');
    restore.stageFile(path('backup.sql'));
    restore.applyPending();
    expect(readTitle(restore.current), 'new');
    expect(restore.previous.readAsBytesSync(), List.filled(5000, 7));
  });

  test('a leftover journal is not applied to the restored data', () {
    createDatabase(restore.current.path, 'old');
    createDatabase(path('backup.sql'), 'new');
    restore.stageFile(path('backup.sql'));
    final journal = File(restore.current.path + '-journal')
      ..writeAsBytesSync([1, 2, 3]);
    restore.applyPending();
    expect(journal.existsSync(), isFalse);
    expect(readTitle(restore.current), 'new');
  });
}
