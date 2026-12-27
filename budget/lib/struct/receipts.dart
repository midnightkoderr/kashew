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
  await syncReceipts();
}

class ReceiptPhoto {
  const ReceiptPhoto(this.name, this.bytes);
  final String name;
  // Null when it can't be opened
  final Uint8List? bytes;
}

Future<List<ReceiptPhoto>> loadReceiptPhotos(String transactionPk) async {
  List<ReceiptPhoto> photos = [
    for (File file in (await getReceiptStore()).photosOf(transactionPk))
      ReceiptPhoto(p.basename(file.path), await _bytesOf(file.readAsBytes())),
  ];
  // Only gives some when the photos are kept in the backup folder
  List<String> inFolder = await autoBackupChannel.invokeListMethod<String>(
          'listReceipts', {"transactionPk": transactionPk}) ??
      [];
  for (String name in inFolder) {
    // Moved there since the app's own were read
    if (photos.any((photo) => photo.name == name)) continue;
    photos.add(ReceiptPhoto(
        name,
        await _bytesOf(autoBackupChannel
            .invokeMethod<Uint8List>('openReceipt', {"name": name}))));
  }
  return photos..sort((a, b) => a.name.compareTo(b.name));
}

Future<Uint8List?> _bytesOf(Future<Uint8List?> reading) async {
  try {
    return await reading;
  } catch (e) {
    print("Could not open a receipt photo: " + e.toString());
    return null;
  }
}

// Brings the backup folder up to date, if photos are kept there. When it fails
// the photos stay in the app, and are tried again later
Future<bool> syncReceipts() async {
  if (receiptsSupported == false) return true;
  try {
    await autoBackupChannel.invokeMethod('syncReceipts');
    return true;
  } catch (e) {
    print("Could not save receipt photos in the folder: " + e.toString());
    return false;
  }
}

// Copies the photos that are missing on this phone from the backup folder.
// `locked`: how many need a password the user didn't enter
Future<({int restored, int locked})> restoreReceipts(
    BuildContext context) async {
  List<String> transactionPks = (await _allTransactionPks()).toList();
  String? password;
  int restored = 0;
  while (true) {
    Map<String, dynamic>? result = await autoBackupChannel
        .invokeMapMethod<String, dynamic>('restoreReceipts',
            {"password": password, "transactionPks": transactionPks});
    restored += (result?["restored"] as int?) ?? 0;
    int locked = (result?["locked"] as int?) ?? 0;
    if (locked == 0) return (restored: restored, locked: 0);
    // Made with a password this phone doesn't know
    password =
        await askForBackupPassword(context, wrongPassword: password != null);
    if (password == null) return (restored: restored, locked: locked);
  }
}
