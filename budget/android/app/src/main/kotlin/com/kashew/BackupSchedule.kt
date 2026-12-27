package com.kashew

import java.util.Calendar
import java.util.TimeZone

/** When automatic backups are due. Has no Android imports, so it can be tested (BackupScheduleTest). */
object BackupSchedule {
    private const val BACKUP_HOUR = 2 // backups run at 2 AM local time
    private const val DAY_MS = 24 * 60 * 60_000L
    private const val HOUR_MS = 60 * 60_000L

    /**
     * The first 2 AM after the last backup, or for a weekly backup the first one about a week later.
     * A backup made during the day never skips the coming night. Only one made in the hour before
     * 2 AM counts as that night's backup.
     */
    fun nextDueMillis(lastBackupMillis: Long, intervalDays: Int, timeZone: TimeZone = TimeZone.getDefault()): Long {
        val earliest = lastBackupMillis + (intervalDays - 1) * DAY_MS + HOUR_MS
        val calendar = Calendar.getInstance(timeZone)
        calendar.timeInMillis = earliest
        calendar.set(Calendar.HOUR_OF_DAY, BACKUP_HOUR)
        calendar.set(Calendar.MINUTE, 0)
        calendar.set(Calendar.SECOND, 0)
        calendar.set(Calendar.MILLISECOND, 0)
        if (calendar.timeInMillis < earliest) calendar.add(Calendar.DAY_OF_YEAR, 1)
        return calendar.timeInMillis
    }
}
