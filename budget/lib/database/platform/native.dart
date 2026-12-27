// native.dart
import 'package:budget/database/restoreDatabase.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:drift/drift.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

Future<FinanceDatabase> constructDb(String dbName,
    {Uint8List? initialDataWeb}) async {
  // the LazyDatabase util lets us find the right location for the file async.
  final db = LazyDatabase(() async {
    // put the database file, called db.sqlite here, into the documents folder
    // for your app.
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, dbName + '.sqlite'));
    // return NativeDatabase(file);
    QueryExecutor foregroundExecutor = NativeDatabase(file);
    QueryExecutor backgroundExecutor = NativeDatabase.createInBackground(file);
    return MultiExecutor(read: foregroundExecutor, write: backgroundExecutor);
  });
  return FinanceDatabase(db);
}

Future<DBFileInfo> getCurrentDBFileInfo() async {
  late Uint8List dbFileBytes;
  late Stream<List<int>> mediaStream;

  final dbFolder = await getApplicationDocumentsDirectory();
  // Export a snapshot, so a write that happens meanwhile can't end up half in it
  final snapshot = File(p.join(dbFolder.path, 'db-export.sqlite'));
  if (await snapshot.exists()) await snapshot.delete();
  try {
    await database.customStatement('VACUUM INTO ?', [snapshot.path]);
    dbFileBytes = await snapshot.readAsBytes();
  } finally {
    if (await snapshot.exists()) await snapshot.delete();
  }
  mediaStream = Stream.value(List<int>.from(dbFileBytes));

  return DBFileInfo(dbFileBytes, mediaStream);
}

Future overwriteDefaultDB(Uint8List dataStore) =>
    throw UnsupportedError("Use stageRestore");

Future<DatabaseRestore> _getDatabaseRestore() async => DatabaseRestore(
      (await getApplicationDocumentsDirectory()).path,
      schemaVersion: schemaVersionGlobal,
    );

// Checks the file and gets it ready to replace the database at the next start.
// Throws BackupRejected, and changes nothing, when it is not a usable backup.
Future<void> stageRestore(String sourcePath) async {
  DatabaseRestore restore = await _getDatabaseRestore();
  await _runStage(restore, sourcePath);
}

// Apart from stageRestore, so the isolate only receives these two values
Future<void> _runStage(DatabaseRestore restore, String sourcePath) =>
    Isolate.run(() => restore.stageFile(sourcePath));

Future<void> deleteTemporaryFile(String path) async {
  File file = File(path);
  if (await file.exists()) await file.delete();
}

Future<bool> hasPreviousDatabase() async =>
    (await _getDatabaseRestore()).previous.exists();

// Gets the data from before the last restore ready to be put back at the next start
Future<void> stageUndoRestore() async =>
    (await _getDatabaseRestore()).stagePrevious();

// Call at the start, before the database is opened
Future<void> applyPendingRestore() async {
  DatabaseRestore restore = await _getDatabaseRestore();
  if (await restore.pending.exists() == false) return;
  // Set first: if the app is closed halfway, the next start finishes the job
  await _setDatabaseJustImported(true);
  try {
    restore.applyPending();
  } catch (e) {
    print("Could not restore the backup: " + e.toString());
    await _setDatabaseJustImported(false);
    restore.discardPending();
  }
}

// Makes initializeSettings load the settings stored in the restored database
Future<void> _setDatabaseJustImported(bool value) async {
  Map<String, dynamic> settings = {};
  try {
    settings = json.decode(sharedPreferences.getString('userSettings') ?? "{}");
  } catch (e) {
    print("Could not read the settings: " + e.toString());
  }
  settings["databaseJustImported"] = value;
  await sharedPreferences.setString('userSettings', json.encode(settings));
}
