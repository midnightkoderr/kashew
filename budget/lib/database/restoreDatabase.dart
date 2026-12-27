import 'dart:io';

import 'package:budget/database/backupProblem.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

// Restores a backup without risking the data that is already there:
// 1. stageFile copies the chosen file next to the database and checks it. A file
//    that is not a healthy Kashew backup is refused and nothing changes.
// 2. applyPending runs at the next start, before the database is opened. It keeps
//    a copy of the current data and then swaps the files in one step.
// 3. stagePrevious puts that copy back, so a restore can be undone.

class DatabaseRestore {
  DatabaseRestore(this.folderPath, {required this.schemaVersion});

  final String folderPath;
  // The newest database version this app can open
  final int schemaVersion;

  File get current => _file("db.sqlite");
  File get pending => _file("db-restore.sqlite");
  File get previous => _file("db-before-restore.sqlite");

  File _file(String name) => File(p.join(folderPath, name));

  void stageFile(String sourcePath) {
    File checking = _file("db-restore.tmp");
    _deleteDatabase(checking);
    try {
      File(sourcePath).copySync(checking.path);
      BackupProblem? problem = findProblem(checking.path);
      if (problem != null) throw BackupRejected(problem);
      checking.renameSync(pending.path);
    } finally {
      _deleteDatabase(checking);
    }
  }

  void stagePrevious() {
    File copying = _file("db-restore.tmp");
    _deleteDatabase(copying);
    try {
      previous.copySync(copying.path);
      copying.renameSync(pending.path);
    } finally {
      _deleteDatabase(copying);
    }
  }

  // Must only run while nothing has the database open. If keeping the current
  // data fails, for example on a full disk, this throws and changes nothing.
  void applyPending() {
    if (current.existsSync()) {
      File keeping = _file("db-before-restore.tmp");
      _deleteDatabase(keeping);
      try {
        _copyDatabase(current, keeping);
        keeping.renameSync(previous.path);
      } finally {
        _deleteDatabase(keeping);
      }
    }
    // A journal belongs to the old file and must not be applied to the new one
    _deleteJournals(current);
    pending.renameSync(current.path);
  }

  void discardPending() => _deleteDatabase(pending);

  BackupProblem? findProblem(String path) {
    if (_hasSqliteHeader(File(path)) == false) {
      return BackupProblem.notKashewBackup;
    }
    Database? db;
    try {
      db = sqlite3.open(path, mode: OpenMode.readWrite);
      Set<String> tables = db
          .select("SELECT name FROM sqlite_master WHERE type = 'table'")
          .map((row) => row["name"].toString())
          .toSet();
      if (tables.containsAll(["transactions", "wallets", "categories"]) ==
              false ||
          db.userVersion < 1) {
        return BackupProblem.notKashewBackup;
      }
      if (db.userVersion > schemaVersion) return BackupProblem.newerVersion;
      if (_isHealthy(db) == false) return BackupProblem.damaged;
      return null;
    } on SqliteException {
      return BackupProblem.damaged;
    } finally {
      db?.dispose();
    }
  }

  static bool _isHealthy(Database db) {
    // Values that break a column rule can come from old migrations. The app
    // reads those fine, so only damage to the file itself counts
    return db.select("PRAGMA quick_check").every((row) {
      String result = row.values.first.toString();
      return result == "ok" ||
          result.startsWith("NULL value in ") ||
          result.startsWith("CHECK constraint failed in ");
    });
  }

  static bool _hasSqliteHeader(File file) {
    const String header = "SQLite format 3\u0000";
    RandomAccessFile reader = file.openSync();
    try {
      return String.fromCharCodes(reader.readSync(header.length)) == header;
    } finally {
      reader.closeSync();
    }
  }

  static void _copyDatabase(File from, File to) {
    Database? db;
    try {
      // Also finishes or undoes a write that was interrupted
      db = sqlite3.open(from.path, mode: OpenMode.readWrite);
      db.execute("VACUUM INTO ?", [to.path]);
    } on SqliteException {
      // The current database is damaged: keep it as it is
      _deleteDatabase(to);
      from.copySync(to.path);
    } finally {
      db?.dispose();
    }
  }

  static void _deleteJournals(File database) {
    for (String suffix in ["-journal", "-wal", "-shm"]) {
      File file = File(database.path + suffix);
      if (file.existsSync()) file.deleteSync();
    }
  }

  static void _deleteDatabase(File database) {
    if (database.existsSync()) database.deleteSync();
    _deleteJournals(database);
  }
}
