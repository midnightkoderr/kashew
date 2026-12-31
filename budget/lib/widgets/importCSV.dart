import 'dart:convert';

import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/editWalletsPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/dropdownSelect.dart';
import 'package:budget/widgets/exportCSV.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:budget/widgets/tableEntry.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/progressBar.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:budget/widgets/textInput.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/struct/commonDateFormats.dart';
import 'package:budget/struct/csvColumns.dart';
import 'package:budget/struct/csvDates.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/csvDuplicates.dart';
import 'package:budget/widgets/viewAllTransactionsButton.dart';
import 'package:drift/drift.dart' hide Column, Table;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'package:csv/csv.dart';
import 'package:flutter_charset_detector/flutter_charset_detector.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:provider/provider.dart';

class ImportCSV extends StatefulWidget {
  const ImportCSV({Key? key}) : super(key: key);

  @override
  State<ImportCSV> createState() => _ImportCSVState();
}

class _ImportCSVState extends State<ImportCSV> {
  _getHeaderIndex(List<String> headers, String header) {
    int index = 0;
    for (String headerEntry in headers) {
      if (header == headerEntry) {
        return index;
      }
      index++;
    }
    return -1;
  }

  Future<String?> _getCSVStringFromBackupFile() async {
    dynamic csvStringOut = await openLoadingPopupTryCatch(() async {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        allowedExtensions: ['csv'],
        type: FileType.custom,
      );

      if (result != null) {
        String csvString;
        if (kIsWeb) {
          List<int> fileBytes = result.files.single.bytes!;
          csvString = utf8.decode(fileBytes);
        } else {
          File file = File(result.files.single.path ?? "");
          Uint8List fileBytes = await file.readAsBytes();
          DecodingResult decoded = await CharsetDetector.autoDecode(fileBytes);
          csvString = decoded.string;
        }
        // print(csvString);
        return csvString;
      } else {
        throw "no-file-selected".tr();
      }
    }, onError: (e) {
      print("Error opening CSV: " + e.toString());
      openPopup(
        context,
        title: "csv-error".tr(),
        description: "consider-csv-template".tr() + "\n" + e.toString(),
        onCancelWithBoxContext: (BuildContext boxContext) async {
          await saveSampleCSV(boxContext: boxContext);
          popRoute(context);
        },
        onCancelLabel: "get-template".tr(),
        icon: appStateSettings["outlinedIcons"]
            ? Icons.error_outlined
            : Icons.error_rounded,
        onSubmitLabel: "ok".tr(),
        onSubmit: () {
          popRoute(context);
        },
        barrierDismissible: false,
      );
    });
    if (csvStringOut is String) {
      return csvStringOut;
    }
    return null;
  }

  Future<void> _assignColumns(String csvString) async {
    try {
      List<List<String>> fileContents = CsvToListConverter().convert(
        csvString,
        eol: '\n',
        shouldParseNumbers: false,
      );
      int maxColumns = fileContents.fold(
          0, (prev, element) => element.length > prev ? element.length : prev);

      // Add missing values to rows with fewer columns
      fileContents = fileContents
          .map((row) => row + List.filled(maxColumns - row.length, ""))
          .toList();

      // Remove blank rows
      fileContents = fileContents
          .where((list) => list.any((element) => element.trim().isNotEmpty))
          .toList();

      int headersIndex =
          _findListIndexWithMultipleNonEmptyStrings(fileContents) ?? 0;
      List<String> headers = fileContents[headersIndex];
      List<String> firstEntry = fileContents[
          _findListIndexWithMultipleNonEmptyStrings(fileContents,
                  afterIndex: headersIndex) ??
              1];
      String dateFormat = "";
      Map<String, Map<String, dynamic>> assignedColumns = {
        "date": {
          "displayName": "date",
          "headerValues": CsvColumns.date,
          "required": true,
          "setHeaderValue": "",
          "setHeaderIndex": -1,
        },
        "amount": {
          "displayName": "amount",
          "headerValues": ["amount"],
          "required": false,
          "setHeaderValue": "",
          "setHeaderIndex": -1,
        },
        // Instead of the amount
        "withdrawals": {
          "displayName": "csv-withdrawals",
          "headerValues": CsvColumns.withdrawals,
          "required": false,
          "setHeaderValue": "",
          "setHeaderIndex": -1,
        },
        "deposits": {
          "displayName": "csv-deposits",
          "headerValues": CsvColumns.deposits,
          "required": false,
          "setHeaderValue": "",
          "setHeaderIndex": -1,
        },
        "category": {
          "displayName": "category",
          "headerValues": ["category", "category name", "categoryname"],
          // Without one it is guessed from the title
          "required": false,
          "setHeaderValue": "",
          "setHeaderIndex": -1,
        },
        "subcategory": {
          "displayName": "subcategory",
          "headerValues": ["subcategory", "subcategory name"],
          "required": false,
          "setHeaderValue": "",
          "setHeaderIndex": -1,
        },
        "name": {
          "displayName": "title",
          "headerValues": CsvColumns.title,
          "required": false,
          "setHeaderValue": "",
          "setHeaderIndex": -1,
        },
        "note": {
          "displayName": "note",
          "headerValues": ["note"],
          "required": false,
          "setHeaderValue": "",
          "setHeaderIndex": -1,
        },
        "wallet": {
          "displayName": "account",
          "headerValues": ["wallet", "account", "accountname", "account name"],
          "required": true,
          "setHeaderValue": "",
          "setHeaderIndex": -1,
          "canSelectCurrentWallet": true,
        },
        // For accounts that don't exist yet
        "currency": {
          "displayName": "currency",
          "headerValues": ["currency"],
          "required": false,
          "setHeaderValue": "",
          "setHeaderIndex": -1,
        },
      };
      for (dynamic key in assignedColumns.keys) {
        String setHeaderValue = determineInitialValue(
            assignedColumns[key]!["headerValues"],
            headers,
            assignedColumns[key]!["required"],
            assignedColumns[key]!["canSelectCurrentWallet"]);
        assignedColumns[key]!["setHeaderValue"] = setHeaderValue;
        assignedColumns[key]!["setHeaderIndex"] =
            _getHeaderIndex(headers, setHeaderValue);
      }

      GlobalKey<_CustomDateFormatInputState> customDateFormatKey = GlobalKey();
      Color containerColor = appStateSettings["materialYou"]
          ? dynamicPastel(
              context,
              Theme.of(context).colorScheme.secondaryContainer,
              amountDark: 0.2,
              amountLight: 0.35,
            )
          : getColor(context, "lightDarkAccentHeavyLight").withOpacity(0.6);
      openBottomSheet(
        context,
        PopupFramework(
          hasPadding: false,
          title: "assign-columns".tr(),
          subtitle: (fileContents.length - 1).toString() +
              " " +
              "transactions-in-the-csv".tr(),
          child: Column(
            children: [
              TableEntry(
                firstEntry: firstEntry,
                headers: headers,
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 18),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 18, vertical: 15),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.only(bottom: 5),
                      child: Container(
                        padding: EdgeInsetsDirectional.symmetric(
                            vertical: 10, horizontal: 15),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadiusDirectional.circular(10),
                          color: containerColor,
                        ),
                        child: CustomDateFormatInput(
                          key: customDateFormatKey,
                          setDateFormat: (value) {
                            dateFormat = value;
                          },
                          // Empty when the date column was not recognized
                          firstDateString:
                              assignedColumns["date"]!["setHeaderIndex"] == -1
                                  ? ""
                                  : firstEntry[assignedColumns["date"]![
                                          "setHeaderIndex"]]
                                      .trim(),
                        ),
                      ),
                    ),
                    for (dynamic key in assignedColumns.keys)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(bottom: 5),
                        child: Container(
                          padding: EdgeInsetsDirectional.symmetric(
                              vertical: 10, horizontal: 15),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadiusDirectional.circular(10),
                            color: containerColor,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  runAlignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    TextFont(
                                      text: assignedColumns[key]!["displayName"]
                                          .toString()
                                          .tr()
                                          .toString()
                                          .capitalizeFirst,
                                      fontSize: 15,
                                    ),
                                    SizedBox(width: 10),
                                    DropdownSelect(
                                      compact: true,
                                      initial: assignedColumns[key]![
                                          "setHeaderValue"],
                                      items: assignedColumns[key]![
                                                  "canSelectCurrentWallet"] ==
                                              true
                                          ? ["~Current Wallet~", ...headers]
                                          : assignedColumns[key]!["required"]
                                              ? [
                                                  ...(assignedColumns[key]?[
                                                              "setHeaderValue"] ==
                                                          ""
                                                      ? [""]
                                                      : []),
                                                  ...headers
                                                ]
                                              : ["~None~", ...headers],
                                      boldedValues: [
                                        "~Current Wallet~",
                                        "~None~"
                                      ],
                                      getLabel: (label) {
                                        if (label == "~Current Wallet~") {
                                          return "~" +
                                              "current-account".tr() +
                                              "~";
                                        } else if (label == "~None~") {
                                          return "~" + "none".tr() + "~";
                                        }
                                        return label;
                                      },
                                      onChanged: (String setHeaderValue) {
                                        assignedColumns[key]![
                                            "setHeaderValue"] = setHeaderValue;
                                        assignedColumns[key]![
                                                "setHeaderIndex"] =
                                            _getHeaderIndex(
                                                headers, setHeaderValue);
                                        if (key == "date") {
                                          customDateFormatKey.currentState
                                              ?.updateFirstDateString(
                                                  firstEntry[assignedColumns[
                                                              "date"]
                                                          ?["setHeaderIndex"]]
                                                      .toString()
                                                      .trim());
                                        }
                                      },
                                      backgroundColor: Theme.of(context)
                                          .colorScheme
                                          .secondaryContainer,
                                      checkInitialValue: true,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 18),
                child: Button(
                  label: "import".tr(),
                  onTap: () async {
                    try {
                      await _importEntries(
                          assignedColumns, dateFormat, fileContents);
                    } catch (e) {
                      openPopup(
                        context,
                        icon: appStateSettings["outlinedIcons"]
                            ? Icons.warning_outlined
                            : Icons.warning_rounded,
                        title: "csv-error".tr(),
                        description:
                            "consider-csv-template".tr() + "\n" + e.toString(),
                        onSubmit: () {
                          popRoute(context);
                        },
                        onSubmitLabel: "ok".tr(),
                        onCancelWithBoxContext:
                            (BuildContext boxContext) async {
                          await saveSampleCSV(boxContext: boxContext);
                          popRoute(context);
                        },
                        onCancelLabel: "get-template".tr(),
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      openPopup(
        context,
        title: "csv-error".tr(),
        description: "consider-csv-template".tr() + "\n" + e.toString(),
        onCancelWithBoxContext: (BuildContext boxContext) async {
          await saveSampleCSV(boxContext: boxContext);
          popRoute(context);
        },
        onCancelLabel: "get-template".tr(),
        icon: appStateSettings["outlinedIcons"]
            ? Icons.error_outlined
            : Icons.error_rounded,
        onSubmitLabel: "ok".tr(),
        onSubmit: () {
          popRoute(context);
        },
        barrierDismissible: false,
      );
    }
  }

  // Returns null if the user closed the popup without choosing
  Future<bool?> _askDayFirst(List<String> dates) async {
    String example = CsvDates.firstUnclear(dates) ?? dates.first;
    String read(bool dayFirst) {
      DateTime? date = CsvDates.parse(example,
          dayFirst: dayFirst, formats: getCommonDateFormats());
      return date == null
          ? example
          : getWordedDateShort(date,
              includeYear: true, showTodayTomorrow: false);
    }

    dynamic result = await openPopup(
      context,
      icon: appStateSettings["outlinedIcons"]
          ? Icons.calendar_month_outlined
          : Icons.calendar_month_rounded,
      title: "csv-date-order-question"
          .tr(namedArgs: {"date": example.trim()}),
      description: "csv-date-order-description".tr(),
      onCancel: () {
        popRoute(context, false);
      },
      onCancelLabel: read(false),
      onSubmit: () {
        popRoute(context, true);
      },
      onSubmitLabel: read(true),
    );
    return result is bool ? result : null;
  }

  Future<void> _importEntries(Map<String, Map<String, dynamic>> assignedColumns,
      String dateFormat, List<List<String>> fileContents) async {
    try {
      //Check to see if all the required parameters have been set
      for (dynamic key in assignedColumns.keys) {
        if (assignedColumns[key]!["setHeaderValue"] == "") {
          throw "Please make sure you select a parameter for each required field.";
        }
        // print(assignedColumns[key]!["setHeaderIndex"]);
      }
      if (["amount", "withdrawals", "deposits"]
          .every((key) => assignedColumns[key]!["setHeaderIndex"] == -1)) {
        throw "csv-no-amount-column".tr();
      }
    } catch (e) {
      throw (e.toString());
    }
    int headersIndex =
        _findListIndexWithMultipleNonEmptyStrings(fileContents) ?? 0;
    int firstEntryIndex = _findListIndexWithMultipleNonEmptyStrings(
            fileContents,
            afterIndex: headersIndex) ??
        1;

    // Rows without an account go to the starred account, or ask if there is none
    int walletIndex = assignedColumns["wallet"]!["setHeaderIndex"];
    bool hasRowWithoutWallet = walletIndex == -1 ||
        fileContents
            .skip(firstEntryIndex)
            .any((row) => row[walletIndex].trim() == "");
    String? defaultWalletPk = hasRowWithoutWallet
        ? await getWalletPkForNewEntries(context)
        : appStateSettings["selectedWalletPk"];
    if (defaultWalletPk == null) return;

    bool? dayFirst = true;
    if (dateFormat == "") {
      int dateIndex = assignedColumns["date"]!["setHeaderIndex"];
      List<String> dates = fileContents
          .skip(firstEntryIndex)
          .map((row) => row[dateIndex])
          .toList();
      dayFirst = CsvDates.isDayFirst(dates) ?? await _askDayFirst(dates);
      if (dayFirst == null) return;
    }

    popRoute(context);
    // Open the progress bar
    // This Widget opened will actually do the importing
    openPopupCustom(
      context,
      title: "importing-loading".tr(),
      child: ImportingEntriesPopup(
        dateFormat: dateFormat,
        dayFirst: dayFirst,
        assignedColumns: assignedColumns,
        fileContents: fileContents,
        defaultWalletPk: defaultWalletPk,
        next: (numberOfErrors, numberOfDuplicates) {
          popRoute(context);
          openPopup(
            context,
            icon: appStateSettings["outlinedIcons"]
                ? Icons.check_circle_outline_outlined
                : Icons.check_circle_outline_rounded,
            title: "done".tr() + "!",
            description: "successfully-imported".tr().capitalizeFirst +
                " " +
                // Subtract one, since we don't count the header of the CSV as an entry
                (fileContents.length -
                        firstEntryIndex -
                        numberOfErrors -
                        numberOfDuplicates)
                    .toString() +
                " " +
                "transactions".tr().toLowerCase() +
                "." +
                (numberOfDuplicates > 0
                    ? (" " +
                        "duplicates-skipped".tr() +
                        ": " +
                        numberOfDuplicates.toString() +
                        ".")
                    : "") +
                (numberOfErrors > 0
                    ? (" " +
                        "errors".tr().capitalizeFirst +
                        ": " +
                        numberOfErrors.toString() +
                        ".")
                    : ""),
            onSubmitLabel: "ok".tr(),
            onSubmit: () {
              popRoute(context);
            },
            barrierDismissible: false,
          );
        },
      ),
      barrierDismissible: false,
    );
    return;
  }

  String determineInitialValue(List<String> headerValues, List<String> headers,
      bool required, bool? canSelectCurrentWallet) {
    for (String header in headers) {
      if (headerValues.contains(CsvColumns.normalize(header))) {
        return header;
      }
    }
    if (canSelectCurrentWallet == true) {
      return "~Current Wallet~";
    }
    if (!required) {
      return "~None~";
    }
    return "";
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SettingsContainer(
          onTap: () async {
            String? csvString = await _getCSVStringFromBackupFile();
            if (csvString != null) {
              _assignColumns(csvString);
            }
          },
          title: "import-csv".tr(),
          // description: "import-csv-description".tr(),
          icon: appStateSettings["outlinedIcons"]
              ? Icons.file_open_outlined
              : Icons.file_open_rounded,
          afterWidget: Builder(builder: (boxContext) {
            return LowKeyButton(
              onTap: () async {
                saveSampleCSV(boxContext: boxContext);
              },
              extraWidget: Padding(
                padding: const EdgeInsetsDirectional.only(start: 4),
                child: Icon(
                  appStateSettings["outlinedIcons"]
                      ? Icons.download_outlined
                      : Icons.download_rounded,
                  size: 18,
                  color: getColor(context, "black").withOpacity(0.5),
                ),
              ),
              text: "template".tr(),
            );
          }),
        ),
      ],
    );
  }
}

class CustomDateFormatInput extends StatefulWidget {
  const CustomDateFormatInput(
      {required this.firstDateString, required this.setDateFormat, super.key});
  final String firstDateString;
  final Function(String dateFormat) setDateFormat;

  @override
  State<CustomDateFormatInput> createState() => _CustomDateFormatInputState();
}

class _CustomDateFormatInputState extends State<CustomDateFormatInput> {
  String setDateFormat = "";
  late String firstDateString = widget.firstDateString;

  updateFirstDateString(String firstDateString) {
    setState(() {
      this.firstDateString = firstDateString;
    });
  }

  @override
  Widget build(BuildContext context) {
    DateTime? dateTimeParsed;
    try {
      dateTimeParsed =
          tryToParseCustomDateFormat(context, setDateFormat, firstDateString);
    } catch (e) {
      dateTimeParsed = null;
    }
    String parsedDateText = dateTimeParsed == null
        ? "???"
        : getWordedDateShort(dateTimeParsed,
                includeYear: true, showTodayTomorrow: false) +
            " " +
            getWordedTime(context.locale.toString(), dateTimeParsed);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.start,
      children: [
        TextFont(
          text: "date-format".tr(),
          fontSize: 15,
        ),
        TextFont(
          text: "example".tr() + " " + "dd/MM/yyyy HH:mm",
          fontSize: 12,
          maxLines: 5,
        ),
        TextFont(
          text: "date-format-note".tr(),
          maxLines: 5,
          fontSize: 12,
        ),
        SizedBox(height: 10),
        TextInput(
          labelText: "date-format".tr(),
          padding: EdgeInsetsDirectional.zero,
          onChanged: (value) {
            setState(() {
              setDateFormat = value;
              widget.setDateFormat(value);
            });
          },
        ),
        AnimatedExpanded(
          expand: setDateFormat != "",
          child: Padding(
            padding: const EdgeInsetsDirectional.only(top: 10, bottom: 5),
            child: Align(
              alignment: AlignmentDirectional.center,
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                runAlignment: WrapAlignment.center,
                direction: Axis.horizontal,
                runSpacing: 5,
                children: [
                  OutlinedContainer(
                    borderRadius: 10,
                    filled: true,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.all(8.0),
                      child: AnimatedSizeSwitcher(
                        child: TextFont(
                          key: ValueKey(firstDateString),
                          text: firstDateString,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.all(8.0),
                    child: Icon(
                      appStateSettings["outlinedIcons"]
                          ? Icons.arrow_forward_outlined
                          : Icons.arrow_forward_rounded,
                    ),
                  ),
                  OutlinedContainer(
                    borderRadius: 10,
                    filled: true,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.all(8.0),
                      child: AnimatedSizeSwitcher(
                        child: TextFont(
                          key: ValueKey(parsedDateText),
                          text: parsedDateText,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        )
      ],
    );
  }
}

Future saveSampleCSV({required BuildContext boxContext}) async {
  await openLoadingPopupTryCatch(() async {
    List<List<dynamic>> csvData = [];
    csvData.add([
      "Date",
      "Amount",
      "Category",
      "Title",
      "Note",
      "Account",
    ]); // Add first row headers
    csvData.add([
      DateTime.now(),
      "-50",
      "Groceries",
      "Fruits and Vegetables",
      "Paid with cash",
      "",
    ]);
    csvData.add([
      DateTime.now(),
      "250",
      "Bills & Fees",
      "Monthly Income",
      "",
      "",
    ]);
    String csv = ListToCsvConverter().convert(csvData);
    String fileName = "kashew-import-template" +
        DateTime.now().millisecondsSinceEpoch.toString() +
        ".csv";
    return saveCSV(boxContext: boxContext, csv: csv, fileName: fileName);
  });
  return;
}

class ImportingEntriesPopup extends StatefulWidget {
  const ImportingEntriesPopup({
    required this.assignedColumns,
    required this.dateFormat,
    required this.dayFirst,
    required this.fileContents,
    required this.defaultWalletPk,
    required this.next,
    Key? key,
  }) : super(key: key);

  final Map<String, Map<String, dynamic>> assignedColumns;
  final String dateFormat;
  // The order of dates such as 05/06/2026
  final bool dayFirst;
  final List<List<String>> fileContents;
  // Used for rows without an account
  final String defaultWalletPk;
  final Function(int numberOfErrors, int numberOfDuplicates) next;

  @override
  State<ImportingEntriesPopup> createState() => _ImportingEntriesPopupState();
}

class ImportingTransactionAndTitle {
  ImportingTransactionAndTitle(this.transaction, this.title);

  Transaction transaction;
  TransactionAssociatedTitle? title;
}

class _ImportingEntriesPopupState extends State<ImportingEntriesPopup> {
  double currentPercent = 0;
  int currentFileLength = 0;
  int currentEntryIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _importEntries(
        widget.assignedColumns, widget.dateFormat, widget.fileContents));
  }

  // Used to guess the category of rows without one, newest first
  List<TransactionAssociatedTitle> savedTitles = [];

  Future<TransactionCategory> _getSubCategory(
      TransactionCategory mainCategory, String name) async {
    Future<List<TransactionCategory>> load() =>
        database.getAllSubCategoriesOfMainCategory(mainCategory.categoryPk);
    TransactionCategory? find(List<TransactionCategory> subCategories) {
      for (TransactionCategory category in subCategories) {
        if (category.name.trim().toLowerCase() == name.trim().toLowerCase())
          return category;
      }
      return null;
    }

    List<TransactionCategory> existing = await load();
    TransactionCategory? found = find(existing);
    if (found != null) return found;
    await database.createOrUpdateCategory(
      insert: true,
      TransactionCategory(
        categoryPk: "-1",
        name: name,
        dateCreated: DateTime.now(),
        dateTimeModified: DateTime.now(),
        order: existing.length,
        income: mainCategory.income,
        iconName: "image.png",
        methodAdded: MethodAdded.csv,
        mainCategoryPk: mainCategory.categoryPk,
      ),
    );
    return find(await load()) ?? mainCategory;
  }

  Future<ImportingTransactionAndTitle> _importEntry(
      Map<String, Map<String, dynamic>> assignedColumns,
      String dateFormat,
      List<String> row,
      int i,
      {int? transactionTypeIndex}) async {
    // Empty when the column is not used
    String cell(String column) {
      int index = assignedColumns[column]!["setHeaderIndex"];
      return index == -1 ? "" : row[index].trim();
    }

    String name = cell("name");

    double? amount = CsvColumns.fromTwoColumns(
      withdrawal: getAmountFromString(cell("withdrawals")),
      deposit: getAmountFromString(cell("deposits")),
    );
    if (amount == null) {
      amount = getAmountFromString(cell("amount"));
      if (amount == null) throw ("Unable to parse amount");
      if (transactionTypeIndex != null) {
        amount = CsvColumns.applyDirection(amount, row[transactionTypeIndex]);
      }
    }

    String note = cell("note");

    String categoryName = cell("category");
    bool hasCategory = categoryName != "";
    TransactionCategory? guessedCategory;
    if (hasCategory == false) {
      int? savedTitle = CsvColumns.findSavedTitle(
          name, savedTitles.map((title) => title.title).toList());
      if (savedTitle != null) {
        guessedCategory = await database
            .getCategoryInstanceOrNull(savedTitles[savedTitle].categoryFk);
      }
      categoryName = "uncategorized".tr();
    }

    String categoryFk = "0";
    TransactionCategory selectedCategory;
    try {
      selectedCategory = guessedCategory ??
          await database.getCategoryInstanceGivenName(categoryName);
    } catch (e) {
      try {
        selectedCategory =
            await database.getCategoryInstanceGivenNameTrim(categoryName);
      } catch (e) {
        // just make a new category, no point in checking associated titles - doesn't make much sense!

        // category not found, check titles
        // try {
        //   if (name != "") {
        //     List result = await getRelatingAssociatedTitle(name);
        //     TransactionAssociatedTitle? associatedTitle = result[0];
        //     if (associatedTitle == null) {
        //       throw ("Can't find a category that matched this title: " + name);
        //     }
        //     selectedCategory =
        //         await database.getCategoryInstance(associatedTitle.categoryFk);
        //   } else {
        //     throw ("error, just make a new category");
        //   }
        // } catch (e) {
        // print(e.toString());
        // just create a category
        int numberOfCategories =
            (await database.getTotalCountOfCategories())[0] ?? 0;
        await database.createOrUpdateCategory(
          insert: true,
          TransactionCategory(
            categoryPk: "-1",
            name: categoryName,
            dateCreated: DateTime.now(),
            dateTimeModified: DateTime.now(),
            order: numberOfCategories,
            income: amount > 0,
            iconName: "image.png",
            methodAdded: MethodAdded.csv,
          ),
        );
        selectedCategory =
            await database.getCategoryInstanceGivenName(categoryName);
      }

      // }
    }
    if (hasCategory &&
        selectedCategory.mainCategoryPk == null &&
        cell("subcategory") != "") {
      selectedCategory =
          await _getSubCategory(selectedCategory, cell("subcategory"));
    }
    categoryFk = selectedCategory.categoryPk;

    // This will cause the app to crash if importing too many, so we now use batching
    // if (name != "") {
    //   // print("attempting to add " + name);
    //   await addAssociatedTitles(name, selectedCategory);
    // }

    String walletFk = "0";
    if (assignedColumns["wallet"]!["setHeaderIndex"] == -1 ||
        row[assignedColumns["wallet"]!["setHeaderIndex"]].toString().trim() ==
            "") {
      walletFk = widget.defaultWalletPk;
    } else {
      try {
        walletFk = (await database.getWalletInstanceGivenName(
                row[assignedColumns["wallet"]!["setHeaderIndex"]]
                    .toString()
                    .trim()))
            .walletPk;
      } catch (e) {
        try {
          walletFk = (await database.getWalletInstanceGivenNameTrim(
                  row[assignedColumns["wallet"]!["setHeaderIndex"]]
                      .toString()
                      .trim()))
              .walletPk;
        } catch (e) {
          try {
            int numberOfWallets =
                (await database.getTotalCountOfWallets())[0] ?? 0;
            String? newCurrency = cell("currency").toLowerCase();
            if (currenciesJSON.containsKey(newCurrency) == false)
              newCurrency = null;
            await database.createOrUpdateWallet(
              insert: true,
              Provider.of<AllWallets>(context, listen: false)
                  .indexedByPk[appStateSettings["selectedWalletPk"]]!
                  .copyWith(
                    walletPk: "-1",
                    name: row[assignedColumns["wallet"]!["setHeaderIndex"]]
                        .toString()
                        .trim(),
                    dateCreated: DateTime.now(),
                    dateTimeModified: Value(DateTime.now()),
                    order: numberOfWallets,
                    // Don't take these over from the main account
                    currency: newCurrency == null
                        ? const Value.absent()
                        : Value(newCurrency),
                    isCredit: false,
                    creditLimit: const Value(null),
                  ),
            );
            walletFk = (await database.getWalletInstanceGivenName(
                    row[assignedColumns["wallet"]!["setHeaderIndex"]]
                        .toString()
                        .trim()))
                .walletPk;
          } catch (e) {
            throw "Wallet not found! If you want to import to the current wallet, please select '~Current Wallet~'. Details: " +
                e.toString();
          }
        }
      }
    }

    DateTime dateCreated;
    try {
      dateCreated = DateTime.parse(
          row[assignedColumns["date"]!["setHeaderIndex"]].toString().trim());
      dateCreated = DateTime(
        dateCreated.year,
        dateCreated.month,
        dateCreated.day,
        dateCreated.hour,
        dateCreated.minute,
        dateCreated.second,
      );
    } catch (e) {
      String stringToParse = row[assignedColumns["date"]!["setHeaderIndex"]]
          .toString()
          .replaceAll("  ", " ")
          .trim();
      if (dateFormat == "") {
        DateTime? result = CsvDates.parse(
          stringToParse,
          dayFirst: widget.dayFirst,
          formats: getCommonDateFormats(),
          locale: context.locale.toString(),
        );
        if (result == null) {
          throw "Failed to parse date and time! Please use the custom 'Date Format' that matches your data. \n\n  Details: " +
              e.toString();
        } else {
          dateCreated = result;
        }
      } else {
        try {
          dateCreated = tryToParseCustomDateFormat(
            context,
            dateFormat,
            stringToParse,
          );
        } catch (e) {
          throw e.toString();
        }
      }
    }

    bool income = amount > 0;

    // if mainCategoryPk == null -> subcategory
    String mainCategoryFk =
        selectedCategory.mainCategoryPk ?? selectedCategory.categoryPk;
    String? subCategoryFk = selectedCategory.mainCategoryPk == null
        ? null
        : selectedCategory.categoryPk;

    return ImportingTransactionAndTitle(
      Transaction(
        transactionPk: "-1",
        name: name,
        amount: amount,
        note: note,
        categoryFk: mainCategoryFk,
        subCategoryFk: subCategoryFk,
        walletFk: walletFk,
        dateCreated: dateCreated,
        dateTimeModified: DateTime.now(),
        income: income,
        paid: true,
        skipPaid: false,
        methodAdded: MethodAdded.csv,
      ),
      // A guess is not something to learn from
      name == "" || hasCategory == false
          ? null
          : TransactionAssociatedTitle(
              associatedTitlePk: "-1",
              categoryFk: categoryFk,
              isExactMatch: false,
              title: name.trim(),
              dateCreated: dateCreated,
              dateTimeModified: DateTime.now(),
              order: 0,
            ),
    );
  }

  Future<void> _importEntries(Map<String, Map<String, dynamic>> assignedColumns,
      String dateFormat, List<List<String>> fileContents) async {
    List<String> skippedError = [];
    int numberOfDuplicates = 0;
    try {
      List<ImportingTransactionAndTitle> parsedRows = [];
      List<TransactionsCompanion> transactionsInserting = [];
      List<AssociatedTitlesCompanion> titlesInserting = [];

      int headersIndex =
          _findListIndexWithMultipleNonEmptyStrings(fileContents) ?? 0;
      int firstEntryIndex = _findListIndexWithMultipleNonEmptyStrings(
              fileContents,
              afterIndex: headersIndex) ??
          1;

      savedTitles = await database.getAllAssociatedTitles();
      // Says whether an amount without a sign is a debit or a credit
      int? transactionTypeIndex =
          CsvColumns.directionIndex(fileContents[headersIndex]);

      for (int i = firstEntryIndex; i < fileContents.length; i++) {
        setState(() {
          currentPercent = i / fileContents.length * 100;
          currentEntryIndex = i;
          currentFileLength = fileContents.length;
        });
        List<String> row = fileContents[i];
        ImportingTransactionAndTitle? transactionAndTitle;
        try {
          transactionAndTitle = await _importEntry(
            assignedColumns,
            dateFormat,
            row,
            i,
            transactionTypeIndex: transactionTypeIndex,
          );
        } catch (e) {
          transactionAndTitle = null;
          skippedError
              .add("Skipping row #" + i.toString() + "\n" + e.toString());
        }
        if (transactionAndTitle == null) continue;
        parsedRows.add(transactionAndTitle);
      }

      // Leave out rows that are already saved, such as when the same file
      // is imported twice
      List<ImportingTransactionAndTitle> rowsToImport = parsedRows;
      if (parsedRows.isNotEmpty) {
        List<DateTime> dates =
            parsedRows.map((row) => row.transaction.dateCreated).toList();
        DateTime earliest = dates.reduce((a, b) => a.isBefore(b) ? a : b);
        DateTime latest = dates.reduce((a, b) => a.isAfter(b) ? a : b);
        List<Transaction> saved =
            await database.getTransactionsBetween(earliest, latest);
        String keyOf(Transaction transaction) => CsvDuplicates.key(
              walletFk: transaction.walletFk,
              date: transaction.dateCreated,
              amount: transaction.amount,
              name: transaction.name,
            );
        List<int> indexes = CsvDuplicates.indexesToImport(
          saved.map(keyOf),
          parsedRows.map((row) => keyOf(row.transaction)).toList(),
        );
        rowsToImport = indexes.map((i) => parsedRows[i]).toList();
        numberOfDuplicates = parsedRows.length - rowsToImport.length;
      }

      for (ImportingTransactionAndTitle transactionAndTitle in rowsToImport) {
        // Use auto generated ID when inserting
        TransactionsCompanion companionTransactionToInsert =
            transactionAndTitle.transaction.toCompanion(true);
        companionTransactionToInsert = companionTransactionToInsert.copyWith(
            transactionPk: Value.absent());
        transactionsInserting.add(companionTransactionToInsert);
        // Use auto generated ID when inserting
        if (transactionAndTitle.title != null) {
          AssociatedTitlesCompanion companionTitleToInsert =
              transactionAndTitle.title!.toCompanion(true);
          companionTitleToInsert = companionTitleToInsert.copyWith(
              associatedTitlePk: Value.absent());
          titlesInserting.add(companionTitleToInsert);
        }
      }

      // Sort and remove duplicate titles
      titlesInserting
          .sort((a, b) => b.dateCreated.value.compareTo(a.dateCreated.value));
      Map<String, AssociatedTitlesCompanion> titlesMap = {};
      for (AssociatedTitlesCompanion item in titlesInserting) {
        titlesMap[item.title.value] = item;
      }
      List<AssociatedTitlesCompanion> filteredList = titlesMap.values.toList();

      await database.createBatchTransactionsOnly(transactionsInserting);
      await database.createBatchAssociatedTitlesOnly(filteredList);
      await database.fixOrderAssociatedTitles();

      if (skippedError.length > 0) {
        await openPopup(
          context,
          title: "csv-error".tr(),
          description: "consider-csv-template".tr() +
              "\n" +
              "Skipped importing " +
              skippedError.length.toString() +
              " entries: " +
              "\n\n" +
              skippedError.take(10).join("\n\n"),
          onCancelWithBoxContext: (BuildContext boxContext) async {
            await saveSampleCSV(boxContext: boxContext);
            popRoute(context);
          },
          onCancelLabel: "get-template".tr(),
          icon: appStateSettings["outlinedIcons"]
              ? Icons.error_outlined
              : Icons.error_rounded,
          onSubmitLabel: "ok".tr(),
          onSubmit: () {
            popRoute(context);
          },
          barrierDismissible: false,
        );
      }

      widget.next(skippedError.length, numberOfDuplicates);
    } catch (e) {
      openPopup(
        context,
        title: "csv-error".tr(),
        description: "consider-csv-template".tr() + "\n" + e.toString(),
        onCancelWithBoxContext: (BuildContext boxContext) async {
          await saveSampleCSV(boxContext: boxContext);
          popRoute(context);
        },
        onCancelLabel: "get-template".tr(),
        icon: appStateSettings["outlinedIcons"]
            ? Icons.error_outlined
            : Icons.error_rounded,
        onSubmitLabel: "ok".tr(),
        onSubmit: () {
          popRoute(context);
          popRoute(context);
        },
        barrierDismissible: false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ProgressBar(
          currentPercent: currentPercent,
          color: Theme.of(context).colorScheme.primary,
        ),
        SizedBox(height: 10),
        TextFont(
          fontSize: 15,
          text: currentEntryIndex.toString() +
              " / " +
              currentFileLength.toString(),
        )
      ],
    );
  }
}

int? _findListIndexWithMultipleNonEmptyStrings(List<List<String>> lists,
    {int? afterIndex}) {
  for (int i = 0; i < lists.length; i++) {
    if (afterIndex != null && i <= afterIndex) {
      continue;
    }
    List<String> innerList = lists[i];
    int nonEmptyCount = innerList.where((str) => str.isNotEmpty).length;

    // There needs to be at least three entries in the row before it is valid!
    // Otherwise we can just ignore it, it is probably just comments in the CSV
    // or other junk written there for documentation
    if (nonEmptyCount > 3) {
      return i;
    }
  }
  return null;
}

DateTime tryToParseCustomDateFormat(
    BuildContext context, String dateFormat, String stringToParse) {
  DateFormat format =
      DateFormat(dateFormat.toString(), context.locale.toString());
  DateTime dateCreated;
  try {
    dateCreated = format.parse(stringToParse);
  } catch (e) {
    try {
      dateCreated = format.parse(stringToParse.replaceAll("  ", " ").trim());
    } catch (e) {
      throw "Failed to parse date and time! Please use the custom 'Date Format' that matches your data. \n\n  Details: " +
          e.toString();
    }
  }
  dateCreated = DateTime(
    dateCreated.year,
    dateCreated.month,
    dateCreated.day,
    dateCreated.hour,
    dateCreated.minute,
    dateCreated.second,
  );
  return dateCreated;
}
