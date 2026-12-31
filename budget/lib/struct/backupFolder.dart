import 'package:budget/functions.dart';
import 'package:budget/struct/backupEncryption.dart';
import 'package:flutter/foundation.dart';

// Inside the backup folder. Everything the user exports goes here, the automatic
// backups next to it are managed by AutoBackup.kt
const String _exportsFolder = "exports";

// Saves a file the user exports in the folder chosen for backups. Returns where it is, or null when no folder is set or it can't be written to:
// save it somewhere else then
Future<String?> saveExportInBackupFolder(
  String fileName,
  List<int> data,
) async {
  if (getPlatform(ignoreEmulation: true) != PlatformOS.isAndroid) return null;
  try {
    return await autoBackupChannel.invokeMethod<String>('saveInFolder', {
      "name": fileName,
      "data": Uint8List.fromList(data),
      "subfolder": _exportsFolder,
    });
  } catch (e) {
    print("Could not save in the backup folder: " + e.toString());
    return null;
  }
}
