package com.kashew

import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Names of automatic backups: kashew_backup_2026-12-31_02-00-01.sql, or .enc with a password. Manual
 * exports have the same name (see exportDB.dart), but are in their own folder, which is never cleaned up.
 * Has no Android imports, so it can be tested (BackupNamesTest).
 */
object BackupNames {
    private const val PREFIX = "kashew_backup_"
    private const val OLD_PREFIX = "kashew-backup-" // before 4.1.0
    private const val SUFFIX = ".sql"
    private const val ENCRYPTED_SUFFIX = ".enc"

    fun create(date: Date, encrypted: Boolean): String =
        PREFIX + SimpleDateFormat("yyyy-MM-dd_HH-mm-ss", Locale.US).format(date) +
            (if (encrypted) ENCRYPTED_SUFFIX else SUFFIX)

    fun isBackup(name: String) = (name.startsWith(PREFIX) || name.startsWith(OLD_PREFIX)) &&
        (name.endsWith(SUFFIX) || name.endsWith(ENCRYPTED_SUFFIX))

    /** Sorts by time, whichever of the two names a backup has */
    fun timeOf(name: String) = name.removePrefix(PREFIX).removePrefix(OLD_PREFIX)
}
