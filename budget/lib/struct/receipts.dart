import 'package:budget/functions.dart';
import 'package:budget/struct/backupEncryption.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/receiptStore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:universal_io/io.dart';

bool get receiptsSupported =>
    getPlatform(ignoreEmulation: true) == PlatformOS.isAndroid;

ReceiptStore? _store;

// Next to the database. ReceiptBackup.kt uses the same folder
Future<ReceiptStore> getReceiptStore() async =>
    _store ??= ReceiptStore(Directory(
        p.join((await getApplicationDocumentsDirectory()).path, "receipts")));

// Takes over a photo from the camera or gallery picker, which made a copy
Future<void> saveReceiptPhoto(String transactionPk, String path) async {
  await (await getReceiptStore()).add(transactionPk, path);
  try {
    await File(path).delete();
  } catch (e) {
    print("Could not delete the temporary photo: " + e.toString());
  }
}

Future<Set<String>> _allTransactionPks() async => {
      for (final row in await database
          .customSelect("SELECT transaction_pk FROM transactions")
          .get())
        row.read<String>("transaction_pk")
    };

Future<void> cleanUpReceipts() async {
  if (kIsWeb || receiptsSupported == false) return;
  try {
    await (await getReceiptStore()).cleanUp(await _allTransactionPks());
  } catch (e) {
    print("Could not clean up the receipt photos: " + e.toString());
  }
}

// Copies the photos that are missing on this phone from the backup folder.
// Returns how many, or null if the user didn't enter the password
Future<int?> restoreReceipts(BuildContext context) async {
  List<String> transactionPks = (await _allTransactionPks()).toList();
  String? password;
  int restored = 0;
  while (true) {
    Map<String, dynamic>? result = await autoBackupChannel
        .invokeMapMethod<String, dynamic>('restoreReceipts',
            {"password": password, "transactionPks": transactionPks});
    restored += (result?["restored"] as int?) ?? 0;
    // Made with a password this phone doesn't know
    if (((result?["locked"] as int?) ?? 0) == 0) return restored;
    password =
        await askForBackupPassword(context, wrongPassword: password != null);
    if (password == null) return restored == 0 ? null : restored;
  }
}
