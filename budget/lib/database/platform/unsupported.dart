// unsupported.dart
import 'dart:typed_data';
import 'package:budget/database/tables.dart';

Future<FinanceDatabase> constructDb(String dbName,
        {Uint8List? initialDataWeb}) =>
    throw UnimplementedError();

Future<DBFileInfo> getCurrentDBFileInfo() => throw UnimplementedError();

Future overwriteDefaultDB(Uint8List dataStore) => throw UnimplementedError();

// Restoring replaces the stored data directly on web, see overwriteDefaultDB
Future<void> stageRestore(String sourcePath) => throw UnimplementedError();

Future<void> deleteTemporaryFile(String path) async {}

Future<bool> hasPreviousDatabase() async => false;

Future<void> stageUndoRestore() => throw UnimplementedError();

Future<void> applyPendingRestore() async {}
