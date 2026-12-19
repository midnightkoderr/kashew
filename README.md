<h1 align="center" style="font-size:28px; line-height:1"><b>Kashew</b></h1>

<div align="center">
  <img alt="Kashew icon" src="branding/icon.png" width="150px">
</div>

<br />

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

## Main Changes

1. **Removed cloud services**: Google sign-in, Firebase sync/backup, Google Drive backup and every other feature that depends on third-party cloud services are disabled. Data is stored only on the local device, for privacy.
2. **Notification-based transaction detection**: Listens to and parses notifications from banks, payment apps and similar sources. It extracts the amount, transaction type and other key details to create transaction records quickly (requires notification access permission).
3. **New native Android widgets**: Current-month expenses, current-month income, current-day expenses and current-day income.
4. **Fixed language display bugs**: Resolved mixed-up or broken translations in some languages, so UI text is accurate and properly laid out.
5. **Simplified UI**: Removed non-essential auxiliary buttons and streamlined the layout to focus on core expense tracking.
6. **Changed category icon selection**: Category icons now match the transaction type (income or expense).

## Known Issues

1. **Widgets:** the monthly and daily expense/income widgets refresh on their own (about every 30 minutes and at midnight), even when Kashew is closed. After a fresh install or update they show empty or old numbers until Kashew has been opened once. The net worth, add and transfer widgets only refresh when Kashew is opened.
2. **Notification detection:** after an install, an update, a restart or a force-stop, Android may not start the detection service until Kashew is opened once. On some phones (Xiaomi, Oppo and similar) it also stops in the background unless battery optimization is turned off and autostart is allowed for Kashew.

## Releasing

1. Bump `version:` in `budget/pubspec.yaml` to the next semantic version, e.g. `2.1.0`. Releases are built by the workflow, which also sets the Android version code from it, so nothing after the version is needed.
2. Add a `< 2.1.0` entry at the top of `getChangelogString()` in `budget/lib/widgets/showChangelog.dart`.
3. Merge to `main`, then run the **Kashew** workflow from `main`. It creates the `v2.1.0` tag and a GitHub Release with the APKs. It stops with a clear message if the version was already released or has no changelog entry.

Runs from any other branch only upload the APKs as a workflow artifact.

## Notes

1. AI was used to build and edit this project (see [AI Disclosure](#ai-disclosure)).
2. With cloud services disabled, data is stored only on the local device. Uninstalling the app or clearing app data will delete your records, so please keep your own local backups.
3. The only network feature in use is syncing exchange-rate data.
4. Notification detection relies on system notification permission. Some apps' notification formats may not be parsed correctly, so treat it as an assistive entry method only.
5. All modifications are released under GPL-3.0, as required by the original project's license.
