import 'package:budget/database/backupProblem.dart';
import 'package:budget/database/platform/shared.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/backupEncryption.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

Future<String?> importDBFileFromDevice(BuildContext context) async {
  // Avoid using a file filter: PlatformException(FilePicker, Unsupported filter....
  FilePickerResult? result = await FilePicker.platform.pickFiles();
  if (result == null) {
    openSnackbar(SnackbarMessage(
      title: "error-importing".tr(),
      description: "no-file-selected".tr(),
      icon: appStateSettings["outlinedIcons"]
          ? Icons.warning_outlined
          : Icons.warning_rounded,
    ));
    return null;
  }

  if (kIsWeb == false) {
    // The current settings go into the database, so an undo brings them back too
    try {
      await backupSettings();
    } catch (e) {
      print("Could not store the settings: " + e.toString());
    }
    String pickedPath = result.files.single.path ?? "";
    String? path = await decryptBackupIfNeeded(context, pickedPath);
    if (path == null) return null;
    try {
      await stageRestore(path);
    } finally {
      // Don't leave a decrypted copy behind
      if (path != pickedPath) await deleteTemporaryFile(path);
    }
    await resetLanguageToSystem(context);
    return result.files.single.name;
  }

  String fileName = result.files.single.name;
  if (fileName.endsWith('.sql') == false &&
      fileName.endsWith('.sqlite') == false) {
    openSnackbar(SnackbarMessage(
      title: "import-warning".tr(),
      description: "import-warning-description".tr(),
      icon: appStateSettings["outlinedIcons"]
          ? Icons.warning_outlined
          : Icons.warning_rounded,
    ));
  }

  Uint8List fileBytes = result.files.single.bytes!;
  await overwriteDefaultDB(fileBytes);
  await resetLanguageToSystem(context);
  await updateSettings("databaseJustImported", true,
      pagesNeedingRefresh: [], updateGlobalState: false);
  return result.files.single.name;
}

Future importDB(BuildContext context, {ignoreOverwriteWarning = false}) async {
  dynamic result = ignoreOverwriteWarning == true
      ? true
      : await openPopup(
          context,
          icon: appStateSettings["outlinedIcons"]
              ? Icons.warning_outlined
              : Icons.warning_rounded,
          title: "data-overwrite-warning".tr(),
          description: "data-overwrite-warning-description".tr(),
          onCancel: () {
            popRoute(context, false);
          },
          onCancelLabel: "cancel".tr(),
          onSubmit: () {
            popRoute(context, true);
          },
          onSubmitLabel: "ok".tr(),
        );
  if (result == true) {
    await openPopup(
      context,
      icon: appStateSettings["outlinedIcons"]
          ? Icons.file_open_outlined
          : Icons.file_open_rounded,
      title: "select-backup-file".tr(),
      description: "select-backup-file-description".tr(),
      onSubmit: () {
        popRoute(context);
      },
      onSubmitLabel: "ok".tr(),
    );
    await openLoadingPopupTryCatch(
      () async {
        return await importDBFileFromDevice(context);
      },
      onError: (error) {
        openSnackbar(SnackbarMessage(
          title: "error-importing".tr(),
          description: error is BackupRejected
              ? getBackupProblemMessage(error.problem)
              : error.toString(),
          icon: appStateSettings["outlinedIcons"]
              ? Icons.warning_outlined
              : Icons.warning_rounded,
          timeout: Duration(milliseconds: 6000),
        ));
      },
      onSuccess: (result) {
        if (result != null)
          restartAppPopup(
            context,
            description: kIsWeb
                ? "refresh-required-to-load-backup".tr()
                : "restart-required-to-load-backup".tr(),
            // codeBlock: result.toString(),
          );
      },
    );
  }
}

String getBackupProblemMessage(BackupProblem problem) {
  switch (problem) {
    case BackupProblem.notKashewBackup:
      return "backup-not-valid".tr();
    case BackupProblem.damaged:
      return "backup-damaged".tr();
    case BackupProblem.newerVersion:
      return "backup-from-newer-version".tr();
  }
}

Future<void> undoRestore(BuildContext context) async {
  dynamic result = await openPopup(
    context,
    icon: appStateSettings["outlinedIcons"]
        ? Icons.undo_outlined
        : Icons.undo_rounded,
    title: "undo-last-restore".tr() + "?",
    description: "undo-last-restore-warning".tr(),
    onCancel: () {
      popRoute(context, false);
    },
    onCancelLabel: "cancel".tr(),
    onSubmit: () {
      popRoute(context, true);
    },
    onSubmitLabel: "restore".tr(),
  );
  if (result != true) return;
  await openLoadingPopupTryCatch(
    () async {
      try {
        await backupSettings();
      } catch (e) {
        print("Could not store the settings: " + e.toString());
      }
      await stageUndoRestore();
    },
    onSuccess: (_) {
      restartAppPopup(
        context,
        description: "restart-required-to-load-backup".tr(),
      );
    },
  );
}

// Shown at the start when the restored database can't be read
Future<void> openDatabaseCorruptedPopup(BuildContext context) async {
  bool canUndo = await hasPreviousDatabase();
  await openPopup(
    context,
    barrierDismissible: false,
    icon: appStateSettings["outlinedIcons"]
        ? Icons.heart_broken_outlined
        : Icons.heart_broken_rounded,
    title: "database-corrupted".tr(),
    description: "database-corrupted-description".tr(),
    onSubmit: () {
      popRoute(context);
      if (canUndo)
        undoRestore(context);
      else
        importDB(context);
    },
    onSubmitLabel:
        canUndo ? "undo-last-restore".tr() : "import-data-file".tr(),
  );
}

// Only shown when the data from before a restore is still there
class UndoRestore extends StatefulWidget {
  const UndoRestore({super.key});

  @override
  State<UndoRestore> createState() => _UndoRestoreState();
}

class _UndoRestoreState extends State<UndoRestore> {
  bool canUndo = false;

  @override
  void initState() {
    super.initState();
    hasPreviousDatabase().then((value) {
      if (mounted) setState(() => canUndo = value);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (canUndo == false) return SizedBox.shrink();
    return SettingsContainer(
      onTap: () async {
        await undoRestore(context);
      },
      title: "undo-last-restore".tr(),
      description: "undo-last-restore-description".tr(),
      icon: appStateSettings["outlinedIcons"]
          ? Icons.undo_outlined
          : Icons.undo_rounded,
    );
  }
}

class ImportDB extends StatelessWidget {
  const ImportDB({super.key});

  @override
  Widget build(BuildContext context) {
    return SettingsContainer(
      onTap: () async {
        await importDB(context);
      },
      title: "import-data-file".tr(),
      icon: appStateSettings["outlinedIcons"]
          ? Icons.download_outlined
          : Icons.download_rounded,
    );
  }
}
