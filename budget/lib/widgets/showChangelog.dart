import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/activityPage.dart';
import 'package:budget/pages/addCategoryPage.dart';
import 'package:budget/pages/creditDebtTransactionsPage.dart';
import 'package:budget/pages/editCategoriesPage.dart';
import 'package:budget/pages/editHomePage.dart';
import 'package:budget/pages/objectivesListPage.dart';
import 'package:budget/pages/settingsPage.dart';
import 'package:budget/pages/walletDetailsPage.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'listItem.dart';

// Device legend
// Apple rejected app update because Android was referenced... We use code names now!
// (i) = iOS
// (A) = Android

String getChangelogString() {
  return """
    < 4.1.2
    Tidied up the code behind the database and the larger pages. Nothing changes in how Kashew works or in your data

    < 4.1.1
    Fixed credit card purchases missing from the Borrowed totals, the list of lent and borrowed transactions and the Borrowed filter
    Fixed the Borrowed label missing on card purchases after correcting the balance of the card
    Changing an account with money in it to a credit card asks how much you owe, so your purchases show as Borrowed. For a card you changed before, use Correct Total Balance once

    < 4.1.0
    Importing a CSV understands bank statements: separate columns for withdrawals and deposits, and no category needed. The category is guessed from titles you used before
    Importing a CSV keeps subcategories, and new accounts get the currency from the file
    Collecting or settling a one-time loan asks for the date and the account, and saves the repayment
    New Extra Reminder under Notifications: be reminded some days before a payment is due
    Titles remember the subcategory too
    Backup files have clearer names: kashew_backup_ for backups and exported data files, and kashew_export_ for CSV files, followed by the date and time
    Exported data files and CSV files are saved in the folder exports inside the backup folder. Without a backup folder they go to Downloads as before
    With Hide Amounts on, home screen widgets hide amounts as well
    Kashew tells you when automatic backups stop working, and no longer tries again every minute
    Budgets that start on the 29th, 30th or 31st use the last day of a shorter month
    Fixed reminders for payments that were deleted or changed
    Fixed repeating payments and transfers to a goal that went on after the goal was reached
    Fixed the budget carry-over not changing after editing an earlier period
    Fixed the total of a search with more than 2,500 results

    < 4.0.1
    Removed parts of the original app that did nothing in Kashew, such as cloud sync and shared budgets
    The language list no longer shows an email address that doesn't belong to Kashew

    < 4.0.0
    New Credit Card accounts: turn on Credit Card when you add or edit an account, and enter its limit if you like. The account then shows what you owe and what is still available, also on the page where you edit it
    What you buy with the card counts as spending on the day you buy it, and shows as Borrowed until you pay the bill
    New Pay Bill button on the card: paying the bill no longer counts as spending a second time
    Bill payments you saved as an expense can be corrected: open the expense and choose Change to bill payment
    Fixed transfers between currencies using a wrong amount when you had to choose the account after tapping the button
    Backups made with this version can't be opened in older versions of Kashew

    < 3.0.0
    New Hide Amounts setting: show amounts blurred or as ****. The eye on the home page shows them until you leave the app
    With the app lock or Hide Amounts on, Kashew is blank in the list of recent apps
    New Budget Alerts: a notification when 80% and 100% of a budget is spent. Turn them off under Notifications
    New Receipt Photos: add photos from the camera or gallery to a transaction. They stay on your phone
    Choose in the backup settings where receipt photos are kept: in the app, in the backup folder or both. They are encrypted in the folder if you set a backup password. Exported data files don't contain them

    < 2.10.0
    Fixed nightly backups being skipped: a backup made during the day no longer cancels the one at 2 AM, and Android can't delay it as easily
    Nothing is saved on nights without changes, so the 3 backups that are kept go back further
    The backup settings show when the next backup runs, and warn when battery saving can stop it
    New Backup Password: encrypt automatic backups and exported data files. Without the password they can't be opened, so keep it safe

    < 2.9.0
    Kashew now finds payments in notifications from any bank or payment app, including amounts in ₹, Rs and INR, and fills in who was paid. Templates are optional
    New Detected Payments list: payments wait there until you add or dismiss them, so a missed notification is no longer lost
    The same payment reported by several apps is only shown once

    < 2.8.4
    Hindi is complete again: newer texts were shown in English
    A completed budget also says so on its own page
    Duplicating a transaction no longer makes a copy when saving it failed
    Amounts and payment details are no longer written to the phone's system log

    < 2.8.3
    Kashew warns when an account's currency has no exchange rate, instead of silently counting it 1 to 1, and asks for the rate when you add such an account
    Deleting or merging an account no longer leaves goals, budgets, spending goals and notification templates pointing to it: amounts are converted and keep their value

    < 2.8.2
    Payments that repeat on the 29th, 30th or 31st no longer move to the start of the next month: a shorter month uses its last day
    A repeating payment on its end date is no longer skipped
    Importing a CSV reads dates such as 25/12/2026 correctly, and asks when a date like 05/06/2026 can mean two things
    Importing a CSV understands more ways of writing amounts, such as 1.234,56 and (500.00)

    < 2.8.1
    Restoring a backup is now safe: the file is checked first, a wrong or damaged file no longer replaces your data, and "Undo Last Restore" in Settings brings back what you had before
    Automatic backups are checked before they are saved, and an incomplete one no longer pushes out a good one
    The budget row stays visible when adding a transaction without any active budgets, so you can add one with +
    Android no longer copies Kashew's data to your Google account. To move to a new phone, use Export and Import data file

    < 2.8.0
    Budgets with a custom period, such as a trip, show as Completed after their end date, and 7 days later they no longer appear when adding a transaction

    < 2.7.1
    You can now remove the star from an account on the Accounts page: with no starred account, new transactions ask which account to use
    The bill splitter and CSV import also ask which account to use when no account is starred, and deleting the starred account no longer stars another one
    Fixed Chinese text and untranslated labels showing up in other languages
    Fixed the app name in Hindi, Bengali, Marathi, Tamil, Telugu, Urdu and other languages, and Traditional Chinese when the language is set to System

    < 2.7.0
    Savings goals with an end date now show how much to put aside each month, and can set up a monthly transfer that counts toward the goal, for example to pay a yearly deposit in one go
    Importing a CSV now skips transactions that are already saved, so importing the same file twice doesn't add them again
    With the app lock on, Kashew asks to unlock again after it has been in the background for a while; choose how long under Lock again after in Settings

    < 2.6.0
    Fixed automatic backups not running every day: they now run at 2 AM, and a missed backup is made when you open the app or restart the phone

    < 2.5.0
    New carry-over for repeating budgets: turn on "Carry over unspent money" when editing a budget and what you don't spend is added to the next period (overspending is not carried)

    < 2.4.0
    Transfers can now repeat: choose Repeat in the Transfer popup for a weekly, monthly or yearly transfer between accounts, starting one period from now, with an optional end date

    < 2.3.0
    Monthly and daily widgets now update by themselves while the app is closed, including at midnight

    < 2.2.0
    New automatic backups: Settings > Backups > Automatic Backup saves a copy of your data to a folder you choose, daily or weekly
    Keeps the 3 most recent backups; restore them with Import data file

    < 2.0.0
    New Refund tab when adding a transaction: the amount is added to the chosen account
    Refund button on an expense: opens a refund pre-filled and dated like the purchase
    Refunds reduce category and budget spending and are not counted as income
    New app icons, Rings and Ledger, each in white and black (OLED)
    Switch the app icon in More > Style > App icon
    The Expense, Income, Refund and Transfer row now scrolls sideways on small screens

    < 1.0.0
    First release of Kashew, a fork of Cashew
    Removed cloud services: Google sign-in, Firebase sync and backups
    Detect transactions from bank and payment notifications
    New Android widgets: monthly and daily expenses and income
    Fixed language display bugs and simplified the interface
    Category icons now match the transaction type
    New Kashew logo and app icons
end""";
}

// If they were not already seen by a user, they are shown at the top of the changelog
Map<String, List<MajorChanges>> getMajorChanges() {
  return {};
}

bool showChangelog(
  BuildContext context, {
  bool forceShow = false,
  bool majorChangesOnly = false,
  Widget? extraWidget,
}) {
  String version = packageInfoGlobal?.version ?? "";

  List<Widget>? changelogPoints = getChangelogPointsWidgets(
    context,
    forceShow: forceShow,
    majorChangesOnly:
        Localizations.localeOf(context).toString().toLowerCase() != "en"
            ? true
            : majorChangesOnly,
  );

  updateSettings(
    "lastLoginVersion",
    version,
    pagesNeedingRefresh: [],
    updateGlobalState: false,
  );

  //Don't show changelog on first login and only show if english, unless forced
  if (changelogPoints != null &&
      changelogPoints.length > 0 &&
      (forceShow ||
          (appStateSettings["numLogins"] > 1
          //   &&  Localizations.localeOf(context).toString().toLowerCase() == "en"
          ))) {
    openBottomSheet(
      context,
      PopupFramework(
        title: "changelog".tr(),
        subtitle: getVersionString(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [(extraWidget ?? SizedBox.shrink()), ...changelogPoints],
        ),
        showCloseButton: true,
      ),
      showScrollbar: true,
    );
    return true;
  }
  return false;
}

List<Widget>? getChangelogPointsWidgets(BuildContext context,
    {bool forceShow = false, bool majorChangesOnly = false}) {
  String changelog = getChangelogString();
  Map<String, List<MajorChanges>> majorChanges = getMajorChanges();
  String version = packageInfoGlobal?.version ?? "";
  int versionInt = parseVersionInt(version);
  int lastLoginVersionInt =
      parseVersionInt(appStateSettings["lastLoginVersion"]);

  if (forceShow || lastLoginVersionInt != versionInt) {
    List<Widget> changelogPoints = [];
    List<Widget> majorChangelogPointsAtTop = [];

    int versionBookmark = versionInt;
    for (String string in changelog.split("\n")) {
      string = string.replaceFirst("    ", ""); // remove the indent

      // Skip android changes on iOS, skip iOS changes on Android
      if (getPlatform() == PlatformOS.isIOS && string.contains(("(A)"))) {
        continue;
      } else if (getPlatform() == PlatformOS.isAndroid &&
          string.contains(("(i)"))) {
        continue;
      }
      string = string.replaceAll("(A)", "Android");
      string = string.replaceAll("(i)", "iOS");

      if (string.startsWith("< ")) {
        if (forceShow) {
          changelogPoints.addAll(getAllMajorChangeWidgetsForVersion(
                  context, string, majorChanges) ??
              []);
        }

        versionBookmark = parseVersionInt(string.replaceAll("< ", ""));
        if (forceShow == false && versionBookmark <= lastLoginVersionInt) {
          continue;
        }

        majorChangelogPointsAtTop.addAll(
            getAllMajorChangeWidgetsForVersion(context, string, majorChanges) ??
                []);

        if (majorChangesOnly == true) {
          continue;
        }

        changelogPoints.add(Padding(
          padding: const EdgeInsetsDirectional.only(bottom: 5, top: 3),
          child: TextFont(
            text: string.replaceAll("< ", ""),
            fontSize: 25,
            maxLines: 10,
            fontWeight: FontWeight.bold,
          ),
        ));
        continue;
      }

      if (majorChangesOnly == true) {
        continue;
      }

      if (forceShow == false && versionBookmark <= lastLoginVersionInt) {
        continue;
      }

      if (string.trim() == "") {
        // this is an empty line
        changelogPoints.add(SizedBox(
          height: 8,
        ));
      } else if (string.trim() != "end") {
        changelogPoints.add(Padding(
          padding: const EdgeInsetsDirectional.only(bottom: 5.5),
          child: TextFont(
            text: string,
            fontSize: 16.5,
            maxLines: 5,
          ),
        ));
      }
    }
    if (changelogPoints.length > 0)
      changelogPoints.add(
        SizedBox(height: 10),
      );

    if (!forceShow) changelogPoints.insertAll(0, majorChangelogPointsAtTop);
    return changelogPoints;
  }
  return null;
}

int parseVersionInt(String versionString) {
  try {
    List<int> parts =
        versionString.split("+").first.split(".").map(int.parse).toList();
    while (parts.length < 3) {
      parts.add(0);
    }
    return parts[0] * 10000 + parts[1] * 100 + parts[2];
  } catch (e) {
    print("Error parsing version number, defaulting to version 0.");
  }
  return 0;
}

String getVersionString() {
  String version = packageInfoGlobal?.version ?? "";
  String buildNumber = packageInfoGlobal?.buildNumber ?? "";
  return "v" +
      version +
      "+" +
      buildNumber +
      ", db-v" +
      schemaVersionGlobal.toString();
}

class MajorChanges {
  MajorChanges(this.title, this.icon, {this.info, this.onTap});

  String title;
  IconData icon;
  List<String>? info;
  Function(BuildContext context)? onTap;
}

List<Widget>? getAllMajorChangeWidgetsForVersion(BuildContext context,
    String version, Map<String, List<MajorChanges>> majorChanges) {
  if (majorChanges[version] == null) return null;
  return [
    SizedBox(height: 5),
    for (MajorChanges majorChange in (majorChanges[version] ?? []))
      Padding(
        padding: const EdgeInsetsDirectional.only(
          bottom: 5,
          top: 5,
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButtonStacked(
                filled: false,
                alignStart: true,
                alignBeside: true,
                padding: EdgeInsetsDirectional.symmetric(
                    horizontal: 20, vertical: 20),
                text: majorChange.title.tr(),
                iconData: majorChange.icon,
                onTap: majorChange.onTap == null
                    ? null
                    : () => majorChange.onTap!(context),
                afterWidget: majorChange.info == null
                    ? null
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (String info in majorChange.info ?? [])
                            ListItem(
                              info.tr(),
                            ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    SizedBox(height: 10),
  ];
}
