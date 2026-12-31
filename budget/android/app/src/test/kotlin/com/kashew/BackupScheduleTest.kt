package com.kashew

import org.junit.Assert.assertEquals
import org.junit.Test
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.TimeZone

class BackupScheduleTest {
    private val zone = TimeZone.getTimeZone("Asia/Kolkata")
    private val format = SimpleDateFormat("yyyy-MM-dd HH:mm", Locale.US).apply { timeZone = zone }

    private fun check(last: String, days: Int, next: String) =
        assertEquals(next, format.format(BackupSchedule.nextDueMillis(format.parse(last)!!.time, days, zone)))

    @Test
    fun everyNightAfterANightlyBackup() = check("2026-12-27 02:00", 1, "2026-12-28 02:00")

    @Test
    fun aBackupDuringTheDayDoesNotSkipTheNight() {
        check("2026-12-27 03:10", 1, "2026-12-28 02:00")
        check("2026-12-27 10:15", 1, "2026-12-28 02:00")
        check("2026-12-27 23:50", 1, "2026-12-28 02:00")
    }

    @Test
    fun aBackupJustBeforeTwoIsEnoughForThatNight() = check("2026-12-27 01:30", 1, "2026-12-28 02:00")

    @Test
    fun weekly() {
        check("2026-12-27 02:00", 7, "2027-01-03 02:00")
        check("2026-12-27 10:15", 7, "2027-01-03 02:00")
    }

    @Test
    fun waitsLongerAfterEachFailure() {
        val delays = (0..6).map { BackupSchedule.retryDelayMillis(it) }
        assertEquals(delays.sorted(), delays)
        assertEquals(0L, delays[0])
        assertEquals(6 * 60 * 60_000L, delays[6])
    }
}
