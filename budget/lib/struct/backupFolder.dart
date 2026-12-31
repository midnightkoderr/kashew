import 'package:budget/functions.dart';
import 'package:budget/struct/backupEncryption.dart';
import 'package:flutter/foundation.dart';

// Inside the backup folder, next to the backups
const String csvExportsFolder = "csv-exports";

// Saves a file in the folder chosen for backups, or in a folder inside it.
// Returns where it is, or null when no folder is set or it can't be written to:
// save it somewhere else then
Future<String?> saveInBackupFolder(
  String fileName,
  List<int> data, {
  String subfolder = "",
}) async {
  if (getPlatform(ignoreEmulation: true) != PlatformOS.isAndroid) return null;
  try {
    return await autoBackupChannel.invokeMethod<String>('saveInFolder', {
      "name": fileName,
      "data": Uint8List.fromList(data),
      "subfolder": subfolder,
    });
  } catch (e) {
    print("Could not save in the backup folder: " + e.toString());
    return null;
  }
}
