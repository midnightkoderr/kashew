package com.kashew

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import android.util.Log
import java.io.File
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * Scheduled local backups: copies the app database to a folder the user picked
 * (Storage Access Framework, so no storage permission is needed) and keeps only the
 * most recent copies. The copy is the same raw database file the manual export saves,
 * so it can be restored with "Import data file".
 */
object AutoBackup {
    private const val TAG = "KashewAutoBackup"
    private const val PREFS = "kashew_auto_backup"
    private const val FILE_PREFIX = "kashew-backup-"
    private const val FILE_SUFFIX = ".sql"
    private const val KEEP = 3
    private const val BACKUP_HOUR = 2 // nightly backups run at 2 AM local time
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

    private fun intervalMillis(context: Context) = intervalDays(context) * AlarmManager.INTERVAL_DAY

    private fun lastBackupMillis(context: Context) = prefs(context).getLong("lastBackupMillis", 0L)

    /**
     * When the next backup is due: the first 02:00 (local time) that is at least one interval, minus a
     * small margin, after the last successful backup. So a nightly backup stays at 2 AM instead of
     * drifting, and one made late in the evening is followed by the 2 AM of the day after next.
     */
    private fun nextDueMillis(context: Context): Long {
        val earliest = lastBackupMillis(context) + intervalMillis(context) - 3 * 60 * 60_000L
        val cal = Calendar.getInstance()
        cal.timeInMillis = earliest
        cal.set(Calendar.HOUR_OF_DAY, BACKUP_HOUR)
        cal.set(Calendar.MINUTE, 0)
        cal.set(Calendar.SECOND, 0)
        cal.set(Calendar.MILLISECOND, 0)
        if (cal.timeInMillis < earliest) cal.add(Calendar.DAY_OF_YEAR, 1)
        return cal.timeInMillis
    }

    /**
     * Schedules the next backup as a one-shot alarm for 2 AM (see nextDueMillis).
     * It is chained: the receiver schedules the next one after every run. A repeating inexact alarm was
     * deferred for hours (or dropped) by Doze and battery savers, so backups silently stopped.
     * Removes the alarm when backups are off. Safe to call any time.
     */
    fun schedule(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarms.cancel(alarmIntent(context))
        if (!isEnabled(context) || treeUri(context) == null) return
        val now = System.currentTimeMillis()
        val due = nextDueMillis(context)
        val triggerAt = if (due <= now) now + 60_000L else due
        // Allowed while idle, so Doze cannot hold it back for hours; no special permission needed
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, alarmIntent(context))
    }

    /**
     * Runs a backup right away when one is overdue (alarms can be missed when the phone was off or the app
     * was force-stopped), then schedules the next one. Call from app start and boot. Blocks on the backup.
     */
    fun catchUp(context: Context) {
        if (!isEnabled(context) || treeUri(context) == null) return
        if (nextDueMillis(context) <= System.currentTimeMillis()) runBackup(context)
        schedule(context)
    }

    // ---- the backup itself -----------------------------------------------------------

    /** Returns true when a new backup file was written. Never throws. */
    @Synchronized
    fun runBackup(context: Context): Boolean {
        val prefs = prefs(context)
        val copy = File(context.cacheDir, "auto-backup.sqlite")
        var target: Uri? = null
        try {
            val tree = treeUri(context) ?: throw IllegalStateException("No backup folder selected")
            if (!hasWritePermission(context, tree)) throw IllegalStateException("No access to the backup folder")
            val dbFile = AppDatabase.file(context)
            if (!dbFile.exists()) throw IllegalStateException("No database to back up yet")
            // Only a checked copy goes to the folder, so a bad one never replaces a good backup
            AppDatabase.copyTo(dbFile, copy)

            val resolver = context.contentResolver
            val parent = DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
            val stamp = SimpleDateFormat("yyyy-MM-dd_HH-mm-ss", Locale.US).format(Date())
            val name = "$FILE_PREFIX$stamp$FILE_SUFFIX"
            val created = DocumentsContract.createDocument(resolver, parent, "application/octet-stream", name)
                ?: throw IllegalStateException("Could not create the backup file")
            target = created
            val out = resolver.openOutputStream(created, "w")
                ?: throw IllegalStateException("Could not write the backup file")
            out.use { stream -> copy.inputStream().use { input -> input.copyTo(stream) } }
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
        saveResult(prefs, true, "ok")
        return true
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

    /** Keeps the KEEP newest backup files (names sort by their timestamp) and deletes the rest. */
    private fun trimOldBackups(context: Context, tree: Uri) {
        val resolver = context.contentResolver
        val treeId = DocumentsContract.getTreeDocumentId(tree)
        val children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, treeId)
        val backups = ArrayList<Pair<String, String>>() // display name to document id
        resolver.query(
            children,
            arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID, DocumentsContract.Document.COLUMN_DISPLAY_NAME),
            null, null, null,
        )?.use { cursor ->
            while (cursor.moveToNext()) {
                val id = cursor.getString(0) ?: continue
                val name = cursor.getString(1) ?: continue
                if (name.startsWith(FILE_PREFIX) && name.endsWith(FILE_SUFFIX)) backups.add(name to id)
            }
        }
        backups.sortByDescending { it.first }
        for ((name, id) in backups.drop(KEEP)) {
            try {
                DocumentsContract.deleteDocument(resolver, DocumentsContract.buildDocumentUriUsingTree(tree, id))
            } catch (e: Exception) {
                Log.w(TAG, "Could not delete old backup $name", e)
            }
        }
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
