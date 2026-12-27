import 'package:budget/functions.dart';
import 'package:budget/struct/backupEncryption.dart';
import 'package:budget/struct/receipts.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/receiptPhotos.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' as intl;

// Scheduled local backups (Android). The native side (AutoBackup.kt) copies the database
// to a folder the user picked on a schedule and keeps only the 3 most recent copies.
const MethodChannel _autoBackupChannel = autoBackupChannel;

bool get _autoBackupSupported =>
    getPlatform(ignoreEmulation: true) == PlatformOS.isAndroid;

Future<Map<String, dynamic>?> _getAutoBackupStatus() async {
  try {
    final result = await _autoBackupChannel.invokeMapMethod<String, dynamic>('getStatus');
    return result;
  } catch (e) {
    print("Could not read the auto backup status: " + e.toString());
    return null;
  }
}

// The settings (accent color, wallets selection, ...) live in shared preferences and are
// stored inside the database copy by backupSettings(). Write them fresh before a backup
// is made, and whenever the app goes to the background so scheduled backups stay current.
class AutoBackupSettingsSync with WidgetsBindingObserver {
  static final AutoBackupSettingsSync _instance = AutoBackupSettingsSync._();
  AutoBackupSettingsSync._();

  static DateTime? _lastSync;

  static void init() {
    if (!_autoBackupSupported) return;
    WidgetsBinding.instance.addObserver(_instance);
  }

  static Future<void> sync() async {
    try {
      await backupSettings();
      _lastSync = DateTime.now();
    } catch (e) {
      print("Could not store the settings for the backup: " + e.toString());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused) return;
    // At most every 10 minutes
    if (_lastSync != null &&
        DateTime.now().difference(_lastSync!) < const Duration(minutes: 10)) {
      return;
    }
    () async {
      final status = await _getAutoBackupStatus();
      if (status?["enabled"] == true) await sync();
    }();
  }
}

class AutoBackupSetting extends StatefulWidget {
  const AutoBackupSetting({super.key});

  @override
  State<AutoBackupSetting> createState() => _AutoBackupSettingState();
}

class _AutoBackupSettingState extends State<AutoBackupSetting>
    with WidgetsBindingObserver {
  Map<String, dynamic>? status;
  bool backingUp = false;
  // Bumped to put the switch back off when picking a folder is cancelled
  int switchReset = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from Android's battery settings, for example
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    final newStatus = await _getAutoBackupStatus();
    if (mounted) setState(() => status = newStatus);
  }

  Future<bool> pickFolder() async {
    // A folder that is gone must not stop the user from choosing another one.
    // Photos that are still in it stay there
    if (photosOnlyInFolder) await bringPhotosIntoApp();
    try {
      final result = await _autoBackupChannel
          .invokeMapMethod<String, dynamic>('pickFolder');
      if (result == null) return false; // cancelled
      if (mounted) setState(() => status = result);
      return true;
    } catch (e) {
      print("Could not pick the backup folder: " + e.toString());
      return false;
    } finally {
      syncReceiptsOrWarn();
    }
  }

  Future<void> backupNow() async {
    if (backingUp) return;
    setState(() => backingUp = true);
    await AutoBackupSettingsSync.sync();
    bool success = false;
    try {
      success = await _autoBackupChannel.invokeMethod<bool>('backupNow') ?? false;
    } catch (e) {
      print("Backup failed: " + e.toString());
    }
    await refresh();
    if (mounted) setState(() => backingUp = false);
    openSnackbar(SnackbarMessage(
      title: success ? "backup-created".tr() : "backup-failed".tr(),
      icon: success
          ? (appStateSettings["outlinedIcons"]
              ? Icons.check_circle_outline
              : Icons.check_circle_rounded)
          : (appStateSettings["outlinedIcons"]
              ? Icons.warning_outlined
              : Icons.warning_rounded),
    ));
  }

  Future<void> restorePhotos() async {
    if (backingUp) return;
    backingUp = true;
    try {
      final result = await restoreReceipts(context);
      if (result.restored > 0 || result.locked == 0) {
        openSnackbar(SnackbarMessage(
          title: "receipt-photos-restored"
              .tr(namedArgs: {"count": result.restored.toString()}),
          icon: appStateSettings["outlinedIcons"]
              ? Icons.receipt_long_outlined
              : Icons.receipt_long_rounded,
        ));
      }
    } catch (e) {
      print("Could not restore the receipt photos: " + e.toString());
      showPhotosNotRestored();
    } finally {
      backingUp = false;
    }
  }

  void showPhotosNotRestored() {
    openSnackbar(SnackbarMessage(
      title: "receipt-photos-restore-failed".tr(),
      icon: appStateSettings["outlinedIcons"]
          ? Icons.warning_outlined
          : Icons.warning_rounded,
    ));
  }

  bool get photosOnlyInFolder =>
      status?["receiptStorage"] == "folder" && status?["folder"] != null;

  // Before something changes that the photos in the folder depend on, all of
  // them are brought into the app. The next sync puts them where they belong.
  // False when some could not be opened, then nothing may be changed
  Future<bool> bringPhotosIntoApp() async {
    try {
      if ((await restoreReceipts(context)).locked == 0) return true;
    } catch (e) {
      print("Could not bring the photos into the app: " + e.toString());
    }
    showPhotosNotRestored();
    return false;
  }

  Future<void> changeReceiptStorage(String storage) async {
    bool changed = false;
    if (storage == "app" || status?["folder"] != null || await pickFolder()) {
      // Also when the folder becomes the only place: it can have photos from
      // before, made with another password
      bool needsAllPhotos = photosOnlyInFolder || storage == "folder";
      if (needsAllPhotos == false || await bringPhotosIntoApp()) {
        try {
          final newStatus = await _autoBackupChannel
              .invokeMapMethod<String, dynamic>(
                  'setReceiptStorage', {"storage": storage});
          if (mounted) setState(() => status = newStatus);
          changed = true;
        } catch (e) {
          print("Could not change where photos are kept: " + e.toString());
        }
      }
    }
    // Shows the old choice again
    if (changed == false && mounted) setState(() => switchReset++);
    await syncReceiptsOrWarn();
  }

  String formatMillis(int? millis) {
    if (millis == null || millis <= 0) return "never".tr().capitalizeFirst;
    return intl.DateFormat.yMMMd()
        .add_jm()
        .format(DateTime.fromMillisecondsSinceEpoch(millis));
  }

  Future<void> changePassword(bool turnOn) async {
    String? password;
    if (turnOn) {
      password = await askForNewBackupPassword(context);
      if (password == null) {
        if (mounted) setState(() => switchReset++); // switch back off
        return;
      }
    }
    if (photosOnlyInFolder && await bringPhotosIntoApp() == false) {
      if (mounted) setState(() => switchReset++);
      return;
    }
    try {
      final newStatus = await _autoBackupChannel
          .invokeMapMethod<String, dynamic>('setPassword', {"password": password});
      if (mounted) setState(() => status = newStatus);
    } catch (e) {
      print("Could not change the backup password: " + e.toString());
      await refresh();
      if (mounted) setState(() => switchReset++);
      return;
    }
    // So there is a backup with the new setting right away
    if (status?["enabled"] == true && status?["folder"] != null) {
      await backupNow();
    } else {
      await syncReceiptsOrWarn();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_autoBackupSupported || status == null) return const SizedBox.shrink();
    final bool enabled = status!["enabled"] == true;
    final String? folder = status!["folder"] as String?;
    // Without a folder, the app is the only place there is
    final String receiptStorage = folder == null
        ? "app"
        : (status!["receiptStorage"] as String?) ?? "both";
    final int days = (status!["intervalDays"] as int?) ?? 1;
    final bool lastFailed = status!["lastResult"] != null &&
        status!["lastResult"] != "ok" &&
        enabled;

    return Column(
      children: [
        SettingsContainerSwitch(
          key: ValueKey("auto-backup-switch-" + switchReset.toString()),
          title: "auto-backup".tr(),
          description: "auto-backup-description".tr(),
          icon: appStateSettings["outlinedIcons"]
              ? Icons.backup_outlined
              : Icons.backup_rounded,
          initialValue: enabled,
          onSwitched: (value) async {
            if (value && folder == null) {
              final picked = await pickFolder();
              if (!picked) {
                if (mounted) setState(() => switchReset++); // switch back off
                return;
              }
            }
            final newStatus = await _autoBackupChannel
                .invokeMapMethod<String, dynamic>('setEnabled', {"enabled": value});
            if (mounted) setState(() => status = newStatus);
            if (value) await backupNow();
          },
        ),
        if (enabled || folder != null) ...[
          SettingsContainer(
            title: "backup-folder".tr(),
            description: folder ?? "backup-folder-not-set".tr(),
            icon: appStateSettings["outlinedIcons"]
                ? Icons.folder_outlined
                : Icons.folder_rounded,
            onTap: () async {
              await pickFolder();
            },
          ),
          SettingsContainerDropdown(
            title: "backup-frequency".tr(),
            icon: appStateSettings["outlinedIcons"]
                ? Icons.schedule_outlined
                : Icons.schedule_rounded,
            initial: days >= 7 ? "weekly" : "daily",
            items: const ["daily", "weekly"],
            getLabel: (item) => item.toString().tr(),
            onChanged: (value) async {
              final newStatus = await _autoBackupChannel
                  .invokeMapMethod<String, dynamic>(
                      'setInterval', {"days": value == "weekly" ? 7 : 1});
              if (mounted) setState(() => status = newStatus);
            },
          ),
          SettingsContainer(
            title: "back-up-now".tr(),
            description: lastFailed
                ? (status!["lastResult"] == "receipts"
                    ? "receipt-photos-backup-failed".tr()
                    : "backup-failed".tr())
                : "last-backup".tr() +
                    ": " +
                    formatMillis(status!["lastBackupMillis"] as int?) +
                    // Checked later than that, but there was nothing new
                    (((status!["lastUnchangedMillis"] as int?) ?? 0) >
                            ((status!["lastBackupMillis"] as int?) ?? 0)
                        ? " (" + "backup-no-changes".tr() + ")"
                        : "") +
                    (status!["nextBackupMillis"] == null
                        ? ""
                        : "\n" +
                            "next-backup".tr() +
                            ": " +
                            formatMillis(status!["nextBackupMillis"] as int?)),
            descriptionColor:
                lastFailed ? Theme.of(context).colorScheme.error : null,
            icon: appStateSettings["outlinedIcons"]
                ? Icons.save_outlined
                : Icons.save_rounded,
            onTap: folder == null
                ? () => openSnackbar(SnackbarMessage(
                      title: "choose-backup-folder-first".tr(),
                    ))
                : backupNow,
          ),
          if (folder != null && photosOnlyInFolder == false)
            SettingsContainer(
              title: "restore-receipt-photos".tr(),
              description: "restore-receipt-photos-description".tr(),
              icon: appStateSettings["outlinedIcons"]
                  ? Icons.receipt_long_outlined
                  : Icons.receipt_long_rounded,
              onTap: restorePhotos,
            ),
          if (enabled && status!["batteryRestricted"] == true)
            SettingsContainer(
              title: "allow-background".tr(),
              description: "allow-background-description".tr(),
              icon: appStateSettings["outlinedIcons"]
                  ? Icons.battery_alert_outlined
                  : Icons.battery_alert_rounded,
              onTap: () async {
                await _autoBackupChannel.invokeMethod('allowBackground');
              },
            ),
        ],
        SettingsContainerDropdown(
          key: ValueKey(
              "receipt-storage-" + receiptStorage + switchReset.toString()),
          title: "receipt-photos".tr(),
          description: ("receipt-storage-" + receiptStorage + "-description")
              .tr(),
          icon: appStateSettings["outlinedIcons"]
              ? Icons.receipt_outlined
              : Icons.receipt_rounded,
          initial: receiptStorage,
          items: const ["app", "folder", "both"],
          getLabel: (item) => ("receipt-storage-" + item.toString()).tr(),
          onChanged: (value) => changeReceiptStorage(value),
        ),
        SettingsContainerSwitch(
          key: ValueKey("backup-password-switch-" + switchReset.toString()),
          title: "backup-password".tr(),
          description: "backup-password-description".tr(),
          icon: appStateSettings["outlinedIcons"]
              ? Icons.key_outlined
              : Icons.key_rounded,
          initialValue: status!["encrypted"] == true,
          onSwitched: changePassword,
        ),
      ],
    );
  }
}
