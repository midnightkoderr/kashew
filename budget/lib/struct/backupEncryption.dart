import 'dart:typed_data';
import 'package:budget/functions.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/textInput.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' hide TextInput;

// Backups can be encrypted with a password. The native side does the encryption,
// because automatic backups run while the app is closed, see BackupCrypto.kt
const MethodChannel autoBackupChannel = MethodChannel('com.kashew/auto_backup');

bool get _isSupported =>
    getPlatform(ignoreEmulation: true) == PlatformOS.isAndroid;

const String encryptedBackupExtension = ".enc";

// Returns null when no password is set. Throws when encrypting failed, so a
// backup is never saved without the password the user asked for
Future<Uint8List?> encryptBackup(List<int> data) async {
  if (_isSupported == false) return null;
  return await autoBackupChannel.invokeMethod<Uint8List>(
      'encrypt', {"data": Uint8List.fromList(data)});
}

// The path of a file that can be restored: the same one, or a decrypted copy.
// Asks for the password when needed. Returns null if the user cancelled
Future<String?> decryptBackupIfNeeded(BuildContext context, String path) async {
  if (_isSupported == false) return path;
  bool isEncrypted = await autoBackupChannel
          .invokeMethod<bool>('isEncryptedFile', {"path": path}) ??
      false;
  if (isEncrypted == false) return path;
  String? password; // the first try is with the password set on this phone
  bool wrongPassword = false;
  while (true) {
    try {
      return await autoBackupChannel.invokeMethod<String>(
          'decryptFile', {"path": path, "password": password});
    } on PlatformException catch (e) {
      if (e.code != "wrong_password") rethrow;
      wrongPassword = password != null;
    }
    password =
        await askForBackupPassword(context, wrongPassword: wrongPassword);
    if (password == null) return null;
  }
}

// Both return null if the user closed the popup
Future<String?> askForBackupPassword(BuildContext context,
        {required bool wrongPassword}) =>
    _openPasswordSheet(
      context,
      title: "enter-backup-password".tr(),
      subtitle: wrongPassword ? "wrong-backup-password".tr() : null,
      confirm: false,
    );

Future<String?> askForNewBackupPassword(BuildContext context) =>
    _openPasswordSheet(
      context,
      title: "backup-password".tr(),
      subtitle: "backup-password-warning".tr(),
      confirm: true,
    );

Future<String?> _openPasswordSheet(
  BuildContext context, {
  required String title,
  required String? subtitle,
  required bool confirm,
}) async {
  dynamic result = await openBottomSheet(
    context,
    popupWithKeyboard: true,
    PopupFramework(
      title: title,
      child: _PasswordInput(subtitle: subtitle, confirm: confirm),
    ),
  );
  return result is String ? result : null;
}

class _PasswordInput extends StatefulWidget {
  const _PasswordInput({required this.subtitle, required this.confirm});
  final String? subtitle;
  // Whether to type it twice
  final bool confirm;

  @override
  State<_PasswordInput> createState() => _PasswordInputState();
}

class _PasswordInputState extends State<_PasswordInput> {
  String password = "";
  String repeated = "";

  bool get canSubmit =>
      password != "" && (widget.confirm == false || password == repeated);

  void submit() {
    if (canSubmit) popRoute(context, password);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (widget.subtitle != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: 12),
            child: TextFont(
              text: widget.subtitle!,
              fontSize: 15,
              maxLines: 10,
            ),
          ),
        TextInput(
          labelText: "password".tr(),
          obscureText: true,
          autocorrect: false,
          autoFocus: true,
          padding: EdgeInsetsDirectional.zero,
          onChanged: (value) => setState(() => password = value),
          onEditingComplete: widget.confirm ? null : submit,
        ),
        if (widget.confirm) ...[
          SizedBox(height: 10),
          TextInput(
            labelText: "repeat-password".tr(),
            obscureText: true,
            autocorrect: false,
            padding: EdgeInsetsDirectional.zero,
            onChanged: (value) => setState(() => repeated = value),
            onEditingComplete: submit,
          ),
        ],
        SizedBox(height: 15),
        Button(
          label: "ok".tr(),
          disabled: canSubmit == false,
          onTap: submit,
        ),
      ],
    );
  }
}
