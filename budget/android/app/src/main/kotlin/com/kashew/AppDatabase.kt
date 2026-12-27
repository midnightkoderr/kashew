package com.kashew

import android.content.Context
import android.database.DatabaseErrorHandler
import android.database.sqlite.SQLiteDatabase
import android.util.Log
import java.io.File
import java.io.RandomAccessFile

/** Access to the app's database file from native code. The app itself (Dart) owns the file. */
object AppDatabase {
    private const val TAG = "KashewDatabase"
    private const val COPY_ATTEMPTS = 5
    private const val COPY_RETRY_MS = 1_000L

    fun file(context: Context) = File(context.getDir("flutter", Context.MODE_PRIVATE), "db.sqlite")

    /**
     * Android's default handler DELETES a database it finds damaged. Only log it: the user's
     * data must never be removed because a widget or a notification could not read it.
     */
    private val keepFileOnError = DatabaseErrorHandler { Log.e(TAG, "The database could not be read") }

    fun openReadOnly(file: File): SQLiteDatabase =
        SQLiteDatabase.openDatabase(file.absolutePath, null, SQLiteDatabase.OPEN_READONLY, keepFileOnError)

    /**
     * Copies the database to [target] and checks the copy. The app can write at any moment, so a
     * copy only counts when no write was under way and nothing changed while copying. Throws when
     * no good copy could be made.
     */
    fun copyTo(source: File, target: File) {
        for (attempt in 1..COPY_ATTEMPTS) {
            if (attempt > 1) Thread.sleep(COPY_RETRY_MS)
            val before = state(source) ?: continue
            source.copyTo(target, overwrite = true)
            if (state(source) == before) {
                check(isHealthy(target)) { "The database copy is damaged" }
                return
            }
        }
        throw IllegalStateException("The database is in use")
    }

    /** Identifies the file's content, or null while a write is under way */
    private fun state(database: File): List<Long>? {
        // SQLite keeps this file for as long as a write is not finished
        if (File(database.path + "-journal").length() > 0L) return null
        // Bytes 24 to 27 of the file are a counter that goes up with every write
        val counter = RandomAccessFile(database, "r").use {
            it.seek(24)
            it.readInt().toLong()
        }
        return listOf(database.length(), database.lastModified(), counter)
    }

    private fun isHealthy(database: File): Boolean {
        openReadOnly(database).use { db ->
            val hasData = db.rawQuery(
                "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'transactions'", null,
            ).use { it.moveToFirst() }
            if (!hasData) return false
            db.rawQuery("PRAGMA quick_check", null).use { cursor ->
                while (cursor.moveToNext()) {
                    val result = cursor.getString(0) ?: return false
                    // Values that break a column rule can come from old migrations; the app reads those
                    // fine, so only damage to the file itself counts (same rule as restoreDatabase.dart)
                    val fine = result == "ok" || result.startsWith("NULL value in ") ||
                        result.startsWith("CHECK constraint failed in ")
                    if (!fine) return false
                }
            }
        }
        return true
    }
}
