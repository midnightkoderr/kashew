package com.kashew

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.provider.DocumentsContract
import android.util.Base64
import android.util.Log
import java.io.File
import java.util.Date

/**
 * Scheduled local backups: copies the app database to a folder the user picked
 * (Storage Access Framework, so no storage permission is needed) and keeps only the
 * most recent copies. The copy is the same raw database file the manual export saves,
 * so it can be restored with "Import data file". With a password the copy is encrypted (BackupCrypto).
 */
object AutoBackup {
    private const val TAG = "KashewAutoBackup"
    private const val PREFS = "kashew_auto_backup"
    private const val KEEP = 3
    private const val ALARM_REQUEST_CODE = 4711

    fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun isEnabled(context: Context) = prefs(context).getBoolean("enabled", false)
    fun treeUri(context: Context): Uri? = prefs(context).getString("treeUri", null)?.let { Uri.parse(it) }
    fun intervalDays(context: Context) = prefs(context).getInt("intervalDays", 1)

    /** Folder name to show the user, e.g. "Documents/Kashew" */
    fun folderLabel(uri: Uri?): String? {
        if (uri == null) return null
        return try {
            Uri.decode(DocumentsContract.getTreeDocumentId(uri)).substringAfter(":", "").ifEmpty { "/" }
        } catch (e: Exception) {
            uri.lastPathSegment
        }
    }

    private fun hasWritePermission(context: Context, uri: Uri): Boolean =
        context.contentResolver.persistedUriPermissions.any { it.uri == uri && it.isWritePermission }

    // ---- scheduling ----------------------------------------------------------------

    private fun alarmIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context,
        ALARM_REQUEST_CODE,
        Intent(context, AutoBackupReceiver::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /** The last time the data was backed up, or was found to be the same as in the last backup */
    private fun lastRunMillis(context: Context) =
        maxOf(prefs(context).getLong("lastBackupMillis", 0L), prefs(context).getLong("lastUnchangedMillis", 0L))

    private fun isReady(context: Context) = isEnabled(context) && treeUri(context) != null

    /** When the next backup runs, or null when automatic backups are off */
    fun nextBackupMillis(context: Context): Long? =
        if (isReady(context)) BackupSchedule.nextDueMillis(lastRunMillis(context), intervalDays(context)) else null

    /** Not before this time after a failure, or 0 */
    private fun retryAtMillis(context: Context): Long {
        val failures = prefs(context).getInt("failures", 0)
        if (failures == 0) return 0L
        return prefs(context).getLong("lastFailureMillis", 0L) + BackupSchedule.retryDelayMillis(failures)
    }

    /** Call when the user changed something that can solve the problem */
    fun forgetFailures(context: Context) {
        prefs(context).edit().remove("failures").remove("lastFailureMillis").apply()
        BackupProblemNotification.cancel(context)
    }

    /** The user is told once, after the second failure in a row: the first can be a coincidence */
    private fun countFailure(context: Context) {
        val failures = prefs(context).getInt("failures", 0) + 1
        prefs(context).edit().putInt("failures", failures)
            .putLong("lastFailureMillis", System.currentTimeMillis()).apply()
        if (failures == 2) BackupProblemNotification.show(context)
    }

    /**
     * Schedules the next backup as a one-shot alarm for 2 AM (see BackupSchedule).
     * It is chained: the receiver schedules the next one after every run. A repeating inexact alarm was
     * deferred for hours (or dropped) by Doze and battery savers, so backups silently stopped.
     * Removes the alarm when backups are off. Safe to call any time.
     */
    fun schedule(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarms.cancel(alarmIntent(context))
        val due = nextBackupMillis(context) ?: return
        val triggerAt = maxOf(due, retryAtMillis(context), System.currentTimeMillis() + 60_000L)
        // An exact alarm is not held back when the app is rarely used. Both kinds work while the phone is idle
        val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()
        try {
            if (exact) alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, alarmIntent(context))
            else alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, alarmIntent(context))
        } catch (e: SecurityException) {
            // The permission was taken away in between
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, alarmIntent(context))
        }
    }

    /**
     * Runs a backup right away when one is overdue (alarms can be missed when the phone was off or the app
     * was force-stopped), then schedules the next one. Call from app start and boot. Blocks on the backup.
     */
    @Synchronized
    fun catchUp(context: Context) {
        val due = nextBackupMillis(context) ?: return
        if (due <= System.currentTimeMillis()) runBackup(context)
        schedule(context)
    }

    @Volatile
    private var lastCheckMillis = 0L

    /**
     * For places that run often, such as the notification service: a second chance when the phone
     * dropped the alarm. Looks at most every 15 minutes. Blocks, so don't call it on the main thread.
     */
    fun catchUpNowAndThen(context: Context) {
        val now = SystemClock.elapsedRealtime()
        if (lastCheckMillis != 0L && now - lastCheckMillis < 15 * 60_000L) return
        lastCheckMillis = now
        // Give the 2 AM alarm itself some time first
        val due = nextBackupMillis(context) ?: return
        if (maxOf(due + 5 * 60_000L, retryAtMillis(context)) <= System.currentTimeMillis()) catchUp(context)
    }

    // ---- password ------------------------------------------------------------------

    /**
     * The key made from the password, or null when backups are not encrypted. It has to be stored, because
     * backups run while nobody is there to type the password. It protects the files in the backup folder,
     * not the phone: the app's own database is right next to it.
     */
    fun encryptionKey(context: Context): BackupCrypto.Key? {
        val prefs = prefs(context)
        val key = prefs.getString("encryptionKey", null) ?: return null
        val salt = prefs.getString("encryptionSalt", null) ?: return null
        return BackupCrypto.Key(
            Base64.decode(key, Base64.NO_WRAP),
            Base64.decode(salt, Base64.NO_WRAP),
            prefs.getInt("encryptionIterations", 0),
        )
    }

    fun isEncrypted(context: Context) = encryptionKey(context) != null

    /** Null or empty turns encryption off. Takes about a second */
    fun setPassword(context: Context, password: String?) {
        val editor = prefs(context).edit()
        if (password.isNullOrEmpty()) {
            editor.remove("encryptionKey").remove("encryptionSalt").remove("encryptionIterations")
        } else {
            val key = BackupCrypto.createKey(password)
            editor.putString("encryptionKey", Base64.encodeToString(key.bytes, Base64.NO_WRAP))
                .putString("encryptionSalt", Base64.encodeToString(key.salt, Base64.NO_WRAP))
                .putInt("encryptionIterations", key.iterations)
        }
        editor.commit()
    }

    /** The data encrypted with the password, or null when no password is set */
    fun encrypt(context: Context, data: ByteArray): ByteArray? =
        encryptionKey(context)?.let { BackupCrypto.encrypt(data, it) }

    fun isEncryptedFile(file: File): Boolean {
        val start = ByteArray(16)
        val length = file.inputStream().use { it.read(start) }
        return length > 0 && BackupCrypto.isEncrypted(start.copyOf(length))
    }

    /** Writes the decrypted backup to a temporary file. Without a password the stored one is tried */
    fun decryptFile(context: Context, file: File, password: String?): File {
        val data = BackupCrypto.decrypt(file.readBytes(), password, encryptionKey(context))
        return File(context.cacheDir, "decrypted-backup.sqlite").apply { writeBytes(data) }
    }

    // ---- the backup itself -----------------------------------------------------------

    /**
     * Returns false when it failed, never throws. Without [force] nothing is written when the data is the same
     * as in the last backup, so the copies that are kept go back further.
     */
    @Synchronized
    fun runBackup(context: Context, force: Boolean = false): Boolean {
        if (!backUpData(context, force)) {
            countFailure(context)
            return false
        }
        return try {
            ReceiptBackup.sync(context)
            forgetFailures(context)
            true
        } catch (e: Exception) {
            // The data itself is safe. The photos are tried again with the next backup
            Log.e(TAG, "Could not back up the receipt photos", e)
            saveResult(prefs(context), false, "receipts")
            countFailure(context)
            false
        }
    }

    private fun backUpData(context: Context, force: Boolean): Boolean {
        val prefs = prefs(context)
        val copy = File(context.cacheDir, "auto-backup.sqlite")
        var target: Uri? = null
        var dataHash = ""
        var name = ""
        try {
            val tree = treeUri(context) ?: throw IllegalStateException("No backup folder selected")
            if (!hasWritePermission(context, tree)) throw IllegalStateException("No access to the backup folder")
            val dbFile = AppDatabase.file(context)
            if (!dbFile.exists()) throw IllegalStateException("No database to back up yet")
            // Only a checked copy goes to the folder, so a bad one never replaces a good backup
            AppDatabase.copyTo(dbFile, copy)

            // A new folder or password needs a new file, even for the same data
            dataHash = AppDatabase.dataHash(copy) + "|" + tree + "|" + prefs.getString("encryptionSalt", "")
            if (!force && dataHash == prefs.getString("lastDataHash", null) &&
                listBackups(context, tree).any { it.first == prefs.getString("lastBackupName", null) }
            ) {
                prefs.edit().putLong("lastUnchangedMillis", System.currentTimeMillis()).putString("lastResult", "ok").apply()
                return true
            }

            val resolver = context.contentResolver
            val parent = DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
            val encrypted = encrypt(context, copy.readBytes())
            name = BackupNames.create(Date(), encrypted = encrypted != null)
            val created = DocumentsContract.createDocument(resolver, parent, "application/octet-stream", name)
                ?: throw IllegalStateException("Could not create the backup file")
            target = created
            val out = resolver.openOutputStream(created, "w")
                ?: throw IllegalStateException("Could not write the backup file")
            out.use { it.write(encrypted ?: copy.readBytes()) }
            target = null // complete, so keep it
        } catch (e: Exception) {
            Log.e(TAG, "Backup failed", e)
            target?.let { deleteIncomplete(context, it) }
            saveResult(prefs, false, e.message ?: "error")
            return false
        } finally {
            copy.delete()
        }
        try {
            treeUri(context)?.let { trimOldBackups(context, it) }
        } catch (e: Exception) {
            Log.w(TAG, "Could not remove old backups", e)
        }
        prefs.edit().putString("lastDataHash", dataHash).putString("lastBackupName", name).apply()
        saveResult(prefs, true, "ok")
        return true
    }

    /**
     * Saves a file the user exports, in the backup folder or in [subfolder] inside it. Returns where it is, or
     * null when no folder is set. Throws when it could not be saved.
     */
    fun saveInFolder(context: Context, name: String, data: ByteArray, subfolder: String): String? {
        val tree = treeUri(context) ?: return null
        if (!hasWritePermission(context, tree)) throw IllegalStateException("No access to the backup folder")
        val resolver = context.contentResolver
        val rootId = DocumentsContract.getTreeDocumentId(tree)
        val root = DocumentsContract.buildDocumentUriUsingTree(tree, rootId)
        val folder = if (subfolder.isEmpty()) {
            root
        } else {
            children(context, tree, rootId).firstOrNull { it.first == subfolder }
                ?.let { DocumentsContract.buildDocumentUriUsingTree(tree, it.second) }
                ?: DocumentsContract.createDocument(
                    resolver, root, DocumentsContract.Document.MIME_TYPE_DIR, subfolder,
                ) ?: throw IllegalStateException("Could not create the folder $subfolder")
        }
        val type = if (name.endsWith(".csv")) "text/csv" else "application/octet-stream"
        val created = DocumentsContract.createDocument(resolver, folder, type, name)
            ?: throw IllegalStateException("Could not create the file")
        try {
            val out = resolver.openOutputStream(created, "w")
                ?: throw IllegalStateException("Could not write the file")
            out.use { it.write(data) }
        } catch (e: Exception) {
            deleteIncomplete(context, created)
            throw e
        }
        return listOf(folderLabel(tree).orEmpty().trimEnd('/'), subfolder, name)
            .filter { it.isNotEmpty() }.joinToString("/")
    }

    /** A half-written file would count as one of the backups to keep */
    private fun deleteIncomplete(context: Context, target: Uri) {
        try {
            DocumentsContract.deleteDocument(context.contentResolver, target)
        } catch (e: Exception) {
            Log.w(TAG, "Could not delete the incomplete backup", e)
        }
    }

    private fun saveResult(prefs: android.content.SharedPreferences, ok: Boolean, result: String) {
        val editor = prefs.edit()
        editor.putString("lastResult", result)
        if (ok) editor.putLong("lastBackupMillis", System.currentTimeMillis())
        editor.apply()
    }

    /** Keeps the KEEP newest backup files (sorted by the time in their name) and deletes the rest. */
    private fun trimOldBackups(context: Context, tree: Uri) {
        for ((name, id) in listBackups(context, tree).sortedByDescending { BackupNames.timeOf(it.first) }.drop(KEEP)) {
            try {
                DocumentsContract.deleteDocument(
                    context.contentResolver, DocumentsContract.buildDocumentUriUsingTree(tree, id),
                )
            } catch (e: Exception) {
                Log.w(TAG, "Could not delete old backup $name", e)
            }
        }
    }

    /** The backup files in the folder: display name to document id */
    private fun listBackups(context: Context, tree: Uri): List<Pair<String, String>> =
        children(context, tree, DocumentsContract.getTreeDocumentId(tree))
            .filter { (name, _) -> BackupNames.isBackup(name) }

    /** Everything in a folder of [tree]: display name to document id. Throws when the folder can't be read */
    fun children(context: Context, tree: Uri, folderId: String): List<Pair<String, String>> {
        val found = ArrayList<Pair<String, String>>()
        val cursor = context.contentResolver.query(
            DocumentsContract.buildChildDocumentsUriUsingTree(tree, folderId),
            arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID, DocumentsContract.Document.COLUMN_DISPLAY_NAME),
            null, null, null,
        ) ?: throw IllegalStateException("The backup folder can't be read")
        cursor.use {
            while (it.moveToNext()) {
                val id = it.getString(0) ?: continue
                val name = it.getString(1) ?: continue
                found.add(name to id)
            }
        }
        return found
    }
}

/** Fired by the repeating alarm */
class AutoBackupReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (!AutoBackup.isEnabled(context)) return
        val pending = goAsync()
        Thread {
            try {
                AutoBackup.runBackup(context.applicationContext)
                AutoBackup.schedule(context.applicationContext)
            } finally {
                pending.finish()
            }
        }.start()
    }
}
