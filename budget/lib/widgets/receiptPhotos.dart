import 'dart:typed_data';

import 'package:budget/colors.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/receipts.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:universal_io/io.dart';

void _showPhotoError(Object error) {
  print("Receipt photo: " + error.toString());
  openSnackbar(SnackbarMessage(
    title: "receipt-photo-failed".tr(),
    icon: appStateSettings["outlinedIcons"]
        ? Icons.warning_outlined
        : Icons.warning_rounded,
  ));
}

Future<void> syncReceiptsOrWarn() async {
  if (await syncReceipts()) return;
  openSnackbar(SnackbarMessage(
    title: "receipt-photo-not-in-folder".tr(),
    icon: appStateSettings["outlinedIcons"]
        ? Icons.warning_outlined
        : Icons.warning_rounded,
  ));
}

// The photos of a transaction, and a button to add one. A new transaction has
// no key yet: its photos wait in `waitingPhotos` until it is saved
class ReceiptPhotos extends StatefulWidget {
  const ReceiptPhotos({
    required this.transactionPk,
    required this.waitingPhotos,
    super.key,
  });
  final String? transactionPk;
  final List<String> waitingPhotos;

  @override
  State<ReceiptPhotos> createState() => _ReceiptPhotosState();
}

class _ReceiptPhotosState extends State<ReceiptPhotos> {
  List<ReceiptPhoto> photos = [];
  bool picking = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (receiptsSupported == false) return;
    try {
      List<ReceiptPhoto> found = widget.transactionPk == null
          ? [
              for (String path in widget.waitingPhotos)
                ReceiptPhoto(path, await File(path).readAsBytes())
            ]
          : await loadReceiptPhotos(widget.transactionPk!);
      if (mounted) setState(() => photos = found);
    } catch (e) {
      _showPhotoError(e);
    }
  }

  Future<void> addPhoto() async {
    if (picking) return;
    FocusScope.of(context).unfocus();
    dynamic source = await openBottomSheet(
      context,
      PopupFramework(
        title: "add-receipt-photo".tr(),
        child: Row(
          children: [
            for (final (source, label, icon) in [
              (
                ImageSource.camera,
                "camera",
                appStateSettings["outlinedIcons"]
                    ? Icons.photo_camera_outlined
                    : Icons.photo_camera_rounded
              ),
              (
                ImageSource.gallery,
                "gallery",
                appStateSettings["outlinedIcons"]
                    ? Icons.photo_library_outlined
                    : Icons.photo_library_rounded
              ),
            ])
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(horizontal: 5),
                  child: OutlinedButtonStacked(
                    text: label.tr(),
                    iconData: icon,
                    onTap: () => popRoute(context, source),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (source is! ImageSource) return;
    picking = true;
    try {
      // Large enough to read a receipt, about 300 KB
      XFile? photo = await ImagePicker().pickImage(
          source: source, maxWidth: 1800, maxHeight: 1800, imageQuality: 75);
      if (photo == null) return;
      if (widget.transactionPk == null) {
        widget.waitingPhotos.add(photo.path);
      } else {
        await saveReceiptPhoto(widget.transactionPk!, photo.path);
        syncReceiptsOrWarn();
      }
    } catch (e) {
      _showPhotoError(e);
    } finally {
      picking = false;
      await load();
    }
  }

  Future<void> openPhoto(ReceiptPhoto photo) async {
    dynamic result = await pushRoute(context, _ReceiptPhotoPage(photo: photo));
    if (result != true) return;
    try {
      if (widget.transactionPk == null) {
        widget.waitingPhotos.remove(photo.name);
        await File(photo.name).delete();
      } else {
        await (await getReceiptStore()).deleteNamed(photo.name);
        syncReceiptsOrWarn();
      }
    } catch (e) {
      _showPhotoError(e);
    }
    await load();
  }

  @override
  Widget build(BuildContext context) {
    if (receiptsSupported == false) return SizedBox.shrink();
    Color background = appStateSettings["materialYou"]
        ? dynamicPastel(
            context, Theme.of(context).colorScheme.secondaryContainer,
            amount: 0.1, inverse: true)
        : getColor(context, "lightDarkAccent");
    const double size = 64;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (ReceiptPhoto photo in photos)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Tooltip(
                  message: "receipt-photo".tr(),
                  child: Tappable(
                    borderRadius: 12,
                    color: background,
                    onTap: () => openPhoto(photo),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(
                        photo.bytes ?? Uint8List(0),
                        width: size,
                        height: size,
                        fit: BoxFit.cover,
                        cacheWidth: 256,
                        errorBuilder: (_, __, ___) => SizedBox(
                          width: size,
                          height: size,
                          child: Icon(Icons.broken_image_outlined),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Tooltip(
              message: "add-receipt-photo".tr(),
              child: Tappable(
                borderRadius: 12,
                color: background,
                onTap: addPhoto,
                child: SizedBox(
                  width: size,
                  height: size,
                  child: Icon(
                    appStateSettings["outlinedIcons"]
                        ? Icons.add_a_photo_outlined
                        : Icons.add_a_photo_rounded,
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Closes with true when the photo has to be deleted
class _ReceiptPhotoPage extends StatelessWidget {
  const _ReceiptPhotoPage({required this.photo});
  final ReceiptPhoto photo;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: "delete".tr(),
            icon: Icon(appStateSettings["outlinedIcons"]
                ? Icons.delete_outlined
                : Icons.delete_rounded),
            onPressed: () async {
              DeletePopupAction? action = await openDeletePopup(
                context,
                title: "delete-receipt-photo-question".tr(),
              );
              if (action == DeletePopupAction.Delete) popRoute(context, true);
            },
          ),
        ],
      ),
      body: InteractiveViewer(
        maxScale: 6,
        child: Center(
          child: Image.memory(
            photo.bytes ?? Uint8List(0),
            errorBuilder: (_, __, ___) => Icon(
              Icons.broken_image_outlined,
              color: Colors.white,
              size: 60,
            ),
          ),
        ),
      ),
    );
  }
}
