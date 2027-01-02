<h1 align="center" style="font-size:28px; line-height:1"><b>Kashew</b></h1>

<div align="center">
  <img alt="Kashew icon" src="branding/icon.png" width="150px">
</div>

<br />

Kashew is a private, offline expense tracker for Android. Your data stays on your phone.

## Features

- **Accounts, categories and budgets:** several accounts with their own currency, categories and subcategories, budgets, savings goals and transfers between accounts. A transfer can **repeat** weekly, monthly or yearly with an optional end date, for example to save toward a trip. A repeating budget can **carry over** the money you didn't spend into the next period. A savings goal with an end date works as a **sinking fund**: it shows how much to put aside each month and can set up that monthly transfer for you.
- **Every kind of transaction:** expenses, income, upcoming, subscriptions, repeating, lent and borrowed money, and **refunds**. A refund goes back to the account you choose and reduces that category's spending instead of counting as income.
- **Detects payments from notifications:** when a bank or payment app notification says you paid or received money, Kashew asks if you want to add it. It works with any app, needs no setup beyond notification access, and keeps what it found in a list until you add or dismiss it.
- **Home screen widgets:** monthly and daily expenses and income, net worth, and quick add buttons.
- **Receipt photos:** add photos from the camera or gallery to a transaction.
- **Budget alerts:** a notification when 80% and 100% of a budget is spent.
- **Hidden amounts:** show amounts blurred or as `****`, and tap the eye on the home page to see them until you leave the app.
- **Backups you control:** export and import your data, plus automatic backups to a folder you choose that keep the 3 most recent copies.
- **Your look:** light, dark and Material You themes, and four app icons (Rings and Ledger, each in white and in pure black for OLED screens), switchable in Settings.
- **Many languages**, CSV import and export. Importing a CSV skips rows that are already in Kashew, so importing the same file twice doesn't add everything again.

## Install

Download the latest APK from the [Releases](../../releases) page: The APK is built for 64-bit (`arm64-v8a`) phones, which is nearly every phone from the last several years; older 32-bit phones are not supported. Android may ask you to allow installing apps from your browser or file manager.

## Privacy

Kashew has no internet permission, so it can't send your data anywhere or download anything. It also opts out of Android's own backup, which would copy the data to your Google account. Notification detection reads notifications on the phone only. There are no accounts, no analytics and no ads. With the app lock on, Kashew asks to unlock again after it has been in the background for a while (1 minute by default; change it under "Lock again after" in Settings). With the app lock or hidden amounts on, the list of recent apps shows Kashew blank; before Android 13 this also blocks screenshots. Because nothing is online, exchange rates are not refreshed automatically.

## Attribution

**Kashew** is a rebranded, modified fork of a chain of open-source projects:

1. [**Cashew**](https://github.com/jameskokoska/Cashew) by [James Kokoska](https://github.com/jameskokoska), the original project.
2. [**ADAIBLOG/Cashew**](https://github.com/ADAIBLOG/Cashew), a fork of the original that Kashew is directly based on.
3. **Kashew**, this project, which builds on the fork above.

All credit for the original app, its design and its core functionality belongs to James Kokoska and the Cashew contributors. Original copyrights remain with their respective authors.

## License

Copyright (C) 2026 midnightkoderr (Kashew modifications)  
Copyright (C) James Kokoska and the Cashew contributors (original work)

Kashew is licensed under the [GNU General Public License v3.0](LICENSE), the same license as upstream Cashew. You are free to use, modify and redistribute it under the terms of that license, including making source code available for any distributed modified versions and keeping the original copyright notices.

## AI Disclosure

This project's modifications, including the code changes, translations and documentation, were built and edited with the help of AI tools. The code may contain mistakes, and its readability may vary. Please review it yourself before relying on it, and always keep backups of your data.

## Changes in Kashew

What this fork adds on top of [ADAIBLOG/Cashew](https://github.com/ADAIBLOG/Cashew):

1. **Refunds**: a Refund tab and a Refund button on expenses. The money goes back to the account you choose and reduces that category's and budget's spending, without counting as income.
2. **Automatic local backups**: scheduled backups (daily or weekly) to a folder you choose, keeping the 3 most recent copies. Details are in [Automatic backups](#automatic-backups) below.
3. **Repeating transfers**: transfers between accounts can repeat weekly, monthly or yearly, starting one period from now, with an optional end date. Kashew records the transfer; it can't move money at your bank.
4. **Carry-over budgets**: turn on "Carry over unspent money" for a repeating expense budget and what you don't spend is added to the next period. Only unspent money carries, and overspending never lowers the next period. It starts from the period you turn it on in.
5. **App icons and releases**: four app icons switchable in Settings, and arm64-v8a release builds with semantic versioning created from `pubspec.yaml`.
6. **Widgets update on their own**: the monthly and daily expense and income widgets now refresh by themselves, about every 30 minutes and at midnight, even when Kashew is closed.
7. **Sinking funds**: open a savings goal that has an end date to see "Save X/month for N months", which is what's left of the goal split equally over the months until the end date, counting this month. "Set up monthly transfer" opens a transfer filled in with that amount, repeating monthly from today until the end date. Choose the account to save into, for example a "PPF Reserve" account. The money that arrives there counts toward the goal. Once the transfer is set up, the goal shows the next scheduled one instead. On the due date, move the money out with a normal transfer. Example: a ₹1,50,000 PPF deposit on 2 April, set up on 26 December, is ₹37,500 a month for 4 months.

## Automatic backups

Turn them on in the backup settings: pick a folder, then choose daily or weekly.

- **What is saved:** a copy of the app's database file, named `kashew_backup_<date>_<time>.sql`. It is the same kind of file the manual export saves, so you restore it with "Import data file".
- **Where:** the folder you pick, using Android's folder picker. Kashew needs no storage permission and can only write to that folder.
- **Receipt photos:** "Receipt photos" in the backup settings sets where they are kept: in the app, in the backup folder, or both (the default). The folder is `imported-receipts` next to the backups. Photos are saved there as soon as you add them, and are encrypted if a password is set.
  - **Backup folder only** saves space, but there is no second copy: if the folder is deleted, the photos are gone. Photos of deleted transactions stay in the folder.
  - **In the app only** leaves photos that are already in the folder where they are.
  - On a new phone, import your data first, choose the same backup folder, then use "Restore receipt photos". Exported data files don't contain photos.
- **Exports:** exported data files and CSV files are saved in `exports` inside the same folder. Without a backup folder, or when it can't be written to, they go to Downloads. Kashew never deletes them. CSV files are not encrypted, also when a password is set.
- **How many:** the 3 most recent backups are kept. Older ones are deleted after each new backup. When nothing changed since the last backup, no new one is made, so the 3 copies go back further. Changed settings alone don't count; "Back up now" always makes one.
- **When:** at 2 AM local time, every night or about once a week. A backup made during the day doesn't skip the coming night. The settings show when the next one runs. The first backup runs as soon as you turn it on.
- **Password (optional):** encrypts automatic backups and exported data files (AES-256), which then end in `.enc`. Importing asks for the password, except on the phone where it is set. **A forgotten password can't be recovered.** Older backups in the folder stay unencrypted until new ones replace them.
- **Checked first:** every backup is copied and checked before it is saved to the folder. A failed backup never replaces a good one.
- **Restoring:** the file you pick is checked, and a wrong or damaged file changes nothing. The data you had before is kept, so "Undo Last Restore" in Settings brings it back.
- **Missed backups:** Kashew runs an overdue backup the next time you open the app or the phone restarts, or when a notification arrives if payment detection is on, then goes back to 2 AM.
- **Reliability:** each backup sets up the next one as a single exact alarm that is allowed to run while the phone is idle. Some phones (Xiaomi, Oppo and similar) still stop apps they consider battery-hungry. The settings offer "Allow Background Use" while battery optimization is on for Kashew.
- **Backup now:** a button in the same settings makes a backup straight away. The settings also show the folder and the time of the last backup.
- **Changes in the app don't trigger a backup.** Edits made after the last backup are only saved by the next one, so export your data by hand before something risky.

## Changes inherited from ADAIBLOG/Cashew

These were made by ADAIBLOG in their fork of Cashew, and Kashew keeps them:

1. **Removed cloud services**: Google sign-in, Firebase sync/backup, Google Drive backup and every other feature that depends on third-party cloud services are disabled. Data is stored only on the local device, for privacy.
2. **Notification-based transaction detection**: Listens to and parses notifications from banks, payment apps and similar sources. It extracts the amount, transaction type and other key details to create transaction records quickly (requires notification access permission).
3. **New native Android widgets**: Current-month expenses, current-month income, current-day expenses and current-day income.
4. **Fixed language display bugs**: Resolved mixed-up or broken translations in some languages, so UI text is accurate and properly laid out.
5. **Simplified UI**: Removed non-essential auxiliary buttons and streamlined the layout to focus on core expense tracking.
6. **Changed category icon selection**: Category icons now match the transaction type (income or expense).

## Known Issues

1. **Other widgets:** the net worth, add and transfer widgets only refresh when Kashew is opened. The monthly and daily widgets show empty numbers on a fresh install until Kashew has been opened once, because there is no data yet.
2. **Notification detection:** after an install, an update, a restart or a force-stop, Android may not start the detection service until Kashew is opened once. On some phones (Xiaomi, Oppo and similar) it also stops in the background unless battery optimization is turned off and autostart is allowed for Kashew.

## Releasing

1. Bump `version:` in `budget/pubspec.yaml` to the next semantic version, e.g. `2.1.0`. Releases are built by the workflow, which also sets the Android version code from it, so nothing after the version is needed.
2. Add a `< 2.1.0` entry at the top of `getChangelogString()` in `budget/lib/widgets/showChangelog.dart`.
3. Merge to `main`. When the merge changes anything under `budget/`, the **Kashew** workflow starts by itself, creates the `v2.1.0` tag and publishes a GitHub Release with the APKs. It stops with a clear message if the version was already released or has no changelog entry. Pushes that only touch docs or `.github/` don't start it; run the workflow by hand from the Actions tab on `main` if you need a release from one of those.

The release is published by a separate job from the build, so if publishing fails, "Re-run failed jobs" repeats only the release and reuses the built APKs.

The workflow only runs on `main`, because only `main` can use the signing key. For a test APK of another branch, open a pull request.

## Notes

1. AI was used to build and edit this project (see [AI Disclosure](#ai-disclosure)).
2. With cloud services disabled, data is stored only on the local device. Uninstalling the app or clearing app data will delete your records, so turn on automatic backups or export your data regularly.
3. Notification detection relies on system notification permission. Some apps' notification formats may not be parsed correctly, so treat it as an assistive entry method only.
4. All modifications are released under GPL-3.0, as required by the original project's license.
